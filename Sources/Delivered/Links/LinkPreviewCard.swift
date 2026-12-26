import SwiftUI
import UIKit

/// Turns URLs inside typed message text into tappable links that keep the
/// bubble's white text, ready for SwiftUI `Text`.
enum LinkText {
    static func attributed(_ text: String, linkColor: Color) -> AttributedString {
        var result = AttributedString()
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return AttributedString(text)
        }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        let matches = detector.matches(in: text, options: [], range: nsRange)
        guard !matches.isEmpty else { return AttributedString(text) }

        var cursor = text.startIndex
        for match in matches {
            guard let range = Range(match.range, in: text), range.lowerBound >= cursor else { continue }
            if cursor < range.lowerBound {
                result.append(AttributedString(String(text[cursor..<range.lowerBound])))
            }
            var piece = AttributedString(String(text[range]))
            if let url = match.url {
                piece.link = url
                piece.underlineStyle = .single
                piece.foregroundColor = linkColor
            }
            result.append(piece)
            cursor = range.upperBound
        }
        if cursor < text.endIndex {
            result.append(AttributedString(String(text[cursor...])))
        }
        return result
    }
}

/// A compact OpenGraph preview card shown just below a message bubble:
/// optional image, domain, title and description. Tapping opens the link in
/// the browser; VoiceOver reads title and domain.
struct LinkPreviewCard: View {
    let preview: LinkPreview

    @Environment(\.openURL) private var openURL

    private var destination: URL? {
        URL(string: preview.url)
    }

    var body: some View {
        if let destination {
            Button {
                openURL(destination)
            } label: {
                VStack(alignment: .leading, spacing: 0) {
                    if let fileName = preview.imageFileName,
                       LinkPreviewFiles.exists(fileName) {
                        LinkPreviewImageView(fileName: fileName)
                            .frame(width: cardWidth, height: 142)
                            .clipped()
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 4) {
                            Image(systemName: "link")
                                .font(.system(size: 10, weight: .semibold))
                            Text(preview.domain)
                                .themeFont(.caption2, weight: .medium)
                                .lineLimit(1)
                        }
                        .foregroundStyle(.secondary)

                        if let title = preview.title, !title.isEmpty {
                            Text(title)
                                .themeFont(.subheadline, weight: .semibold)
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        if let description = preview.description, !description.isEmpty {
                            Text(description)
                                .themeFont(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(width: cardWidth, alignment: .leading)
                }
                .background(.regularMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(.white.opacity(0.24), lineWidth: 0.7)
                }
                .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
                .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Link preview: \(preview.title ?? preview.domain)")
            .accessibilityValue(preview.domain)
            .accessibilityHint("Opens the link in the browser")
        }
    }

    private var cardWidth: CGFloat { 280 }
}

private struct LinkPreviewImageView: View {
    let fileName: String

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color.primary.opacity(0.06)
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .task(id: fileName) {
            image = await LinkPreviewImageCache.shared.image(for: fileName)
        }
        .accessibilityHidden(true)
    }
}
