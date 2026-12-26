import Foundation
import SwiftData
import UIKit

/// A fetched link preview, before its image is written to disk.
struct FetchedLinkPreview: Sendable {
    var url: String
    var title: String?
    var description: String?
    var siteName: String?
    /// Already downscaled JPEG bytes for the OG image, when one was found.
    var imageData: Data?
}

enum LinkPreviewFetchError: Error {
    case unsafeURL
    case badResponse
    case cancelled
}

/// Fetches a link's OpenGraph metadata and image **directly** from the site:
/// no Delivered server, no proxy, no cookies, no cache, no credentials.
/// Used only when the user sends a link and Link Previews is on.
enum LinkPreviewFetcher {
    static func fetch(url: URL) async -> FetchedLinkPreview? {
        guard LinkPreviewExtractor.isSafeRemoteURL(url) else { return nil }

        let htmlRequest = makeRequest(url: url, accept: "text/html,application/xhtml+xml;q=0.9,*/*;q=0.5")
        guard let (htmlData, response) = try? await BoundedHTTPFetcher.fetch(request: htmlRequest, maxBytes: 450_000),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              !htmlData.isEmpty else {
            return nil
        }
        // Only parse HTML pages; a direct file or API response has no OG tags.
        if let mime = http.mimeType?.lowercased(),
           !mime.contains("html") && !mime.contains("xml") && !mime.contains("text") {
            return nil
        }

        let baseURL = response?.url ?? url
        guard let metadata = HTMLMetadataParser.parse(htmlData, baseURL: baseURL) else { return nil }

        var imageData: Data?
        if let imageURL = metadata.imageURL, LinkPreviewExtractor.isSafeRemoteURL(imageURL) {
            let imageRequest = makeRequest(url: imageURL, accept: "image/avif,image/webp,image/png,image/jpeg,image/*;q=0.8")
            if let (download, imageResponse) = try? await BoundedHTTPFetcher.fetch(request: imageRequest, maxBytes: 2_500_000),
               let imageHTTP = imageResponse as? HTTPURLResponse,
               (200..<300).contains(imageHTTP.statusCode) {
                if let mime = imageHTTP.mimeType?.lowercased(), mime.hasPrefix("image/") || mime == "application/octet-stream" {
                    imageData = LinkPreviewFiles.process(download)
                } else {
                    imageData = LinkPreviewFiles.process(download)
                }
            }
        }

        guard metadata.title != nil || metadata.description != nil || metadata.siteName != nil || imageData != nil else {
            return nil
        }

        return FetchedLinkPreview(
            url: url.absoluteString,
            title: metadata.title,
            description: metadata.description,
            siteName: metadata.siteName,
            imageData: imageData
        )
    }

    private static func makeRequest(url: URL, accept: String) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 10
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue(accept, forHTTPHeaderField: "Accept")
        request.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")
        request.setValue(
            "Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Mobile/15E148 Safari/604.1",
            forHTTPHeaderField: "User-Agent"
        )
        return request
    }
}

// MARK: - Bounded, cookie-free HTTP fetcher

/// One request with a hard response-size cap, https-only redirects checked
/// against the same host rules, and no cookie or cache storage.
private final class BoundedHTTPFetcher: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let maxBytes: Int
    private let maxRedirects = 5
    private var redirects = 0
    private var data = Data()
    private var response: URLResponse?
    private var task: URLSessionDataTask?
    private var session: URLSession?
    private var continuation: CheckedContinuation<(Data, URLResponse?), Error>?
    private var reachedLimit = false
    private var finished = false

    private init(maxBytes: Int) {
        self.maxBytes = maxBytes
    }

    static func fetch(request: URLRequest, maxBytes: Int) async throws -> (Data, URLResponse?) {
        let fetcher = BoundedHTTPFetcher(maxBytes: maxBytes)
        return try await fetcher.start(request: request)
    }

    private func start(request: URLRequest) async throws -> (Data, URLResponse?) {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            let configuration = URLSessionConfiguration.ephemeral
            configuration.httpCookieStorage = nil
            configuration.httpShouldSetCookies = false
            configuration.urlCache = nil
            configuration.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            configuration.urlCredentialStorage = nil
            configuration.timeoutIntervalForRequest = 10
            configuration.timeoutIntervalForResource = 14
            configuration.waitsForConnectivity = false
            let queue = OperationQueue()
            queue.maxConcurrentOperationCount = 1
            let session = URLSession(configuration: configuration, delegate: self, delegateQueue: queue)
            self.session = session
            let task = session.dataTask(with: request)
            self.task = task
            task.resume()
        }
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? {
        redirects += 1
        guard redirects <= maxRedirects, let url = request.url, LinkPreviewExtractor.isSafeRemoteURL(url) else {
            return nil
        }
        return request
    }

    func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive response: URLResponse,
        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
    ) {
        self.response = response
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive chunk: Data) {
        guard !finished else { return }
        let remaining = maxBytes - data.count
        if chunk.count > remaining {
            if remaining > 0 {
                data.append(chunk.prefix(remaining))
            }
            reachedLimit = true
            dataTask.cancel()
            return
        }
        data.append(chunk)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard !finished else { return }
        if reachedLimit {
            finish(.success((data, response)))
            return
        }
        if let error {
            finish(.failure(error))
            return
        }
        finish(.success((data, response)))
    }

    private func finish(_ result: Result<(Data, URLResponse?), Error>) {
        guard !finished else { return }
        finished = true
        task?.cancel()
        session?.invalidateAndCancel()
        continuation?.resume(with: result)
        continuation = nil
    }
}

// MARK: - HTML metadata parser

private struct ParsedMetadata {
    var title: String?
    var description: String?
    var siteName: String?
    var imageURL: URL?
}

private enum HTMLMetadataParser {
    static func parse(_ data: Data, baseURL: URL) -> ParsedMetadata? {
        let html = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .isoLatin1)
            ?? String(decoding: data, as: UTF8.self)
        guard !html.isEmpty else { return nil }

        let metas = parseMetaTags(html)
        let pageTitle = firstMatch(
            pattern: "<title[^>]*>(.*?)</title>",
            in: html,
            options: [.caseInsensitive, .dotMatchesLineSeparators]
        )

        func meta(_ keys: String...) -> String? {
            for key in keys {
                if let value = metas[key.lowercased()] {
                    let cleaned = clean(value)
                    if !cleaned.isEmpty { return cleaned }
                }
            }
            return nil
        }

        let title = truncate(meta("og:title", "twitter:title") ?? pageTitle.flatMap { cleanAndDecode($0) }, limit: 140)
        let description = truncate(meta("og:description", "twitter:description", "description"), limit: 240)
        let siteName = truncate(meta("og:site_name", "application-name"), limit: 60)

        var imageURL: URL?
        if let rawImage = meta("og:image:secure_url", "og:image", "og:image:url", "twitter:image", "twitter:image:src") {
            let decoded = decodeEntities(rawImage).trimmingCharacters(in: .whitespacesAndNewlines)
            if let resolved = URL(string: decoded, relativeTo: baseURL)?.absoluteURL {
                imageURL = resolved
            }
        }

        return ParsedMetadata(title: title, description: description, siteName: siteName, imageURL: imageURL)
    }

    private static func parseMetaTags(_ html: String) -> [String: String] {
        var result: [String: String] = [:]
        guard let tagRegex = try? NSRegularExpression(pattern: "<meta\\b[^>]*>", options: [.caseInsensitive]) else {
            return result
        }
        guard let attrRegex = try? NSRegularExpression(
            pattern: "([a-zA-Z_:][-a-zA-Z0-9_:.]*)\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|([^\\s>]+))",
            options: []
        ) else {
            return result
        }
        let nsHTML = html as NSString
        for tag in tagRegex.matches(in: html, options: [], range: NSRange(location: 0, length: nsHTML.length)) {
            let tagString = nsHTML.substring(with: tag.range)
            let nsTag = tagString as NSString
            var attributes: [String: String] = [:]
            for attr in attrRegex.matches(in: tagString, options: [], range: NSRange(location: 0, length: nsTag.length)) {
                let key = nsTag.substring(with: attr.range(at: 1)).lowercased()
                let value: String
                if attr.range(at: 2).location != NSNotFound {
                    value = nsTag.substring(with: attr.range(at: 2))
                } else if attr.range(at: 3).location != NSNotFound {
                    value = nsTag.substring(with: attr.range(at: 3))
                } else if attr.range(at: 4).location != NSNotFound {
                    value = nsTag.substring(with: attr.range(at: 4))
                } else {
                    continue
                }
                attributes[key] = value
            }
            guard let content = attributes["content"], !content.isEmpty else { continue }
            let keys = [attributes["property"], attributes["name"], attributes["itemprop"]]
                .compactMap { $0?.lowercased() }
                .filter { !$0.isEmpty }
            for key in keys where result[key] == nil {
                result[key] = content
            }
        }
        return result
    }

    private static func firstMatch(
        pattern: String,
        in text: String,
        options: NSRegularExpression.Options
    ) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return nil }
        let nsText = text as NSString
        guard let match = regex.firstMatch(in: text, options: [], range: NSRange(location: 0, length: nsText.length)),
              match.numberOfRanges > 1 else { return nil }
        return nsText.substring(with: match.range(at: 1))
    }

    private static func cleanAndDecode(_ raw: String) -> String {
        clean(decodeEntities(raw))
    }

    private static func clean(_ raw: String) -> String {
        let decoded = decodeEntities(raw)
        return decoded
            .replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func truncate(_ value: String?, limit: Int) -> String? {
        guard let value, !value.isEmpty else { return nil }
        if value.count <= limit { return value }
        return String(value.prefix(limit - 1)).trimmingCharacters(in: .whitespaces) + "…"
    }

    private static func decodeEntities(_ raw: String) -> String {
        var text = raw
        let named: [(String, String)] = [
            ("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"),
            ("&apos;", "'"), ("&nbsp;", " "), ("&mdash;", "—"), ("&ndash;", "–"),
            ("&hellip;", "…"), ("&rsquo;", "’"), ("&lsquo;", "‘"), ("&ldquo;", "“"),
            ("&rdquo;", "”"), ("&copy;", "©"), ("&reg;", "®"), ("&trade;", "™"),
        ]
        for (entity, replacement) in named {
            text = text.replacingOccurrences(of: entity, with: replacement, options: .caseInsensitive)
        }
        if let regex = try? NSRegularExpression(pattern: "&#(x?)([0-9a-fA-F]+);", options: [.caseInsensitive]) {
            let nsText = text as NSString
            let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsText.length))
            for match in matches.reversed() {
                let hexFlag = nsText.substring(with: match.range(at: 1)).lowercased() == "x"
                let digits = nsText.substring(with: match.range(at: 2))
                let value = UInt32(digits, radix: hexFlag ? 16 : 10)
                if let value, let scalar = UnicodeScalar(value) {
                    text = (text as NSString).replacingCharacters(in: match.range, with: String(Character(scalar)))
                }
            }
        }
        return text
    }
}

// MARK: - Loading a preview into a message

@MainActor
enum LinkPreviewLoader {
    /// Fetches metadata for a just-sent link and attaches it to the message.
    /// Runs entirely off the main thread except for the final SwiftData save.
    static func load(for messageID: UUID, urlString: String, in context: ModelContext) async {
        guard let url = URL(string: urlString), LinkPreviewExtractor.isSafeRemoteURL(url) else { return }
        guard let fetched = await LinkPreviewFetcher.fetch(url: url) else { return }
        guard !Task.isCancelled else { return }

        var imageFileName: String?
        if let imageData = fetched.imageData {
            do {
                try LinkPreviewFiles.prepareDirectory()
                let name = LinkPreviewFiles.newFileName()
                let destination = LinkPreviewFiles.url(for: name)
                try imageData.write(to: destination, options: .atomic)
                LinkPreviewFiles.protect(destination)
                imageFileName = name
            } catch {
                imageFileName = nil
            }
        }

        let descriptor = FetchDescriptor<Message>(predicate: #Predicate<Message> { $0.id == messageID })
        guard let message = try? context.fetch(descriptor).first else {
            LinkPreviewFiles.remove(imageFileName)
            return
        }
        if let old = message.linkPreview?.imageFileName {
            LinkPreviewFiles.remove(old)
        }
        message.linkPreview = LinkPreview(
            url: fetched.url,
            title: fetched.title,
            description: fetched.description,
            siteName: fetched.siteName,
            imageFileName: imageFileName
        )
        try? context.save()
    }
}
