import Foundation

/// OpenGraph metadata for a link in a typed message. Stored as JSON in
/// `Message.linkPreviewData`; the preview image lives in `LinkPreviewFiles`.
struct LinkPreview: Codable, Equatable, Hashable, Sendable {
    var url: String
    var title: String?
    var description: String?
    var siteName: String?
    var imageFileName: String?

    var domain: String {
        LinkPreviewExtractor.displayDomain(for: url)
    }
}

extension Message {
    /// The decoded link preview for this message, if one was fetched.
    var linkPreview: LinkPreview? {
        get {
            guard let linkPreviewData else { return nil }
            return try? JSONDecoder().decode(LinkPreview.self, from: linkPreviewData)
        }
        set {
            if let newValue, let data = try? JSONEncoder().encode(newValue) {
                linkPreviewData = data
            } else {
                linkPreviewData = nil
            }
        }
    }
}

/// What the Link Previews setting listens to. On by default; turning it off
/// restores links as plain text and stops all network requests.
enum LinkPreviewSettings {
    static let enabledKey = "delivered.linkPreviews"
    static let defaultEnabled = true
}

/// Finds https links in typed text and keeps fetches away from local networks.
enum LinkPreviewExtractor {
    /// The first https link in `text` that is safe to fetch a preview for.
    static func firstPreviewURLString(in text: String) -> String? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return nil
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        for match in detector.matches(in: text, options: [], range: range) {
            guard let url = match.url, isSafeRemoteURL(url) else { continue }
            return url.absoluteString
        }
        return nil
    }

    /// Only https URLs with a public host and no embedded credentials are fetched.
    /// Loopback, link-local, private ranges and intranet names are refused.
    static func isSafeRemoteURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), scheme == "https",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.user == nil,
              components.password == nil,
              let host = url.host?.lowercased(),
              !host.isEmpty else {
            return false
        }
        return !isPrivateHost(host)
    }

    static func displayDomain(for urlString: String) -> String {
        guard let host = URL(string: urlString)?.host?.lowercased(), !host.isEmpty else {
            return urlString
        }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    static func isPrivateHost(_ host: String) -> Bool {
        var name = host.lowercased()
        if name.hasPrefix("["), name.hasSuffix("]") {
            name = String(name.dropFirst().dropLast())
        }
        if name == "localhost" || name.hasSuffix(".local") || name.hasSuffix(".home.arpa") {
            return true
        }
        if name.contains(":") {
            // IPv6 literals: loopback, unspecified, link-local, ULA and multicast.
            if name == "::1" || name == "::" || name.hasPrefix("fe8") || name.hasPrefix("fe9")
                || name.hasPrefix("fea") || name.hasPrefix("feb") || name.hasPrefix("fc")
                || name.hasPrefix("fd") || name.hasPrefix("ff") {
                return true
            }
            if name.hasPrefix("::ffff:") {
                return isPrivateIPv4(String(name.dropFirst(7)))
            }
            return false
        }
        if isIPv4Literal(name) {
            return isPrivateIPv4(name)
        }
        // Single-label hostnames are intranet hosts.
        return !name.contains(".")
    }

    private static func isIPv4Literal(_ host: String) -> Bool {
        let parts = host.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return false }
        return parts.allSatisfy { part in
            !part.isEmpty && part.allSatisfy(\.isNumber) && Int(part).map { (0...255).contains($0) } == true
        }
    }

    private static func isPrivateIPv4(_ host: String) -> Bool {
        let parts = host.split(separator: ".").compactMap { Int($0) }
        guard parts.count == 4 else { return true }
        let a = parts[0], b = parts[1]
        if a == 0 || a == 10 || a == 127 || a >= 224 { return true }
        if a == 100 && (64...127).contains(b) { return true }
        if a == 169 && b == 254 { return true }
        if a == 172 && (16...31).contains(b) { return true }
        if a == 192 && b == 168 { return true }
        if a == 198 && (18...19).contains(b) { return true }
        return false
    }
}
