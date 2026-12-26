import CoreImage
import SwiftUI
import UIKit

/// A snapshot of the person being edited, used to dress the live preview.
struct BackgroundPreviewPerson: Equatable {
    var name: String
    var mode: AvatarMode
    var photoData: Data?
    var emoji: String
    var colorID: String
}

/// A miniature conversation card: the person's avatar and name pill, a sample
/// bubble, and a glass composer, all over the chosen background.
struct ThreadBackgroundPreview: View {
    let background: ThreadBackground?
    var stagedPhotoData: Data?
    var stagedPhotoID: UUID?
    let person: BackgroundPreviewPerson
    var showsChangePill = false
    /// When false the sample thread floats directly over a parent's backdrop
    /// (used by the live Theme editor) instead of drawing its own miniature.
    var showsBackdrop = true
    /// The theme this miniature should wear (font, bubble, default glow).
    /// Defaults to the app's active theme.
    var previewTheme: AppTheme? = nil

    @Environment(\.appTheme) private var environmentTheme

    private var displayName: String {
        let trimmed = person.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Someone" : trimmed
    }

    private var previewEmoji: String? {
        guard person.mode == .emoji else { return nil }
        let cleaned = AvatarPalette.sanitizedEmoji(person.emoji)
        return cleaned.isEmpty ? "🙂" : cleaned
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            if showsBackdrop {
                ThreadBackgroundView(
                    background: background,
                    stagedPhotoData: stagedPhotoData,
                    stagedPhotoID: stagedPhotoID,
                    animated: false,
                    densityScale: 0.55,
                    maxFPS: 60
                )
            }

            VStack(spacing: 0) {
                VStack(spacing: 2) {
                    AvatarCircle(
                        name: displayName,
                        photoData: person.mode == .photo ? person.photoData : nil,
                        emoji: previewEmoji,
                        colorID: person.colorID,
                        size: 42,
                        showsBorder: false
                    )
                    .shadow(color: .black.opacity(0.16), radius: 5, y: 2)

                    HStack(spacing: 2) {
                        Text(displayName)
                            .themeFont(.caption2, weight: .semibold)
                            .lineLimit(1)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 7, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2.5)
                    .glassEffect(.regular, in: .capsule)
                }
                .padding(.top, 9)

                Spacer(minLength: 0)

                HStack {
                    Spacer(minLength: 44)
                    Text("Thinking of you.")
                        .themeFont(.footnote, weight: .medium)
                        .foregroundStyle(Palette.onBubble)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(BubbleBackground())
                }
                .padding(.horizontal, 14)

                Spacer(minLength: 0)

                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 26, height: 26)
                        .glassEffect(.regular, in: .circle)

                    HStack(spacing: 0) {
                        Text("Message")
                            .themeFont(.caption)
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                        Image(systemName: "mic")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 26)
                    .glassEffect(.regular, in: .capsule)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
            }

            if showsChangePill {
                HStack(spacing: 3) {
                    Image(systemName: "paintbrush.fill")
                        .font(.system(size: 9, weight: .semibold))
                    Text("Change")
                        .themeFont(.caption2, weight: .semibold)
                }
                .foregroundStyle(.primary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .glassEffect(.regular, in: .capsule)
                .padding(9)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .environment(\.appTheme, previewTheme ?? environmentTheme)
        .environment(\.font, (previewTheme ?? environmentTheme).fontChoice.font(.body))
    }
}

/// Finds a sensible hue to seed a colour background from the person's avatar.
enum AvatarHueMatch {
    static func hue(for person: BackgroundPreviewPerson) -> Double? {
        switch person.mode {
        case .emoji:
            let uiColor = UIColor(AvatarPalette.color(for: person.colorID))
            return hue(of: uiColor)
        case .photo:
            guard let data = person.photoData else { return nil }
            return averageHue(of: data)
        }
    }

    private static func hue(of color: UIColor) -> Double? {
        var h: CGFloat = 0
        var s: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        guard color.getHue(&h, saturation: &s, brightness: &b, alpha: &a) else { return nil }
        return Double(h)
    }

    /// Averages the avatar photo down to one pixel, then reads its hue.
    /// Near-grey photos return nil so the button stays disabled.
    private static func averageHue(of data: Data) -> Double? {
        guard let ciImage = CIImage(data: data) else { return nil }
        let extent = ciImage.extent
        guard !extent.isEmpty,
              let filter = CIFilter(name: "CIAreaAverage") else { return nil }
        filter.setValue(ciImage, forKey: kCIInputImageKey)
        filter.setValue(CIVector(cgRect: extent), forKey: kCIInputExtentKey)
        guard let output = filter.outputImage else { return nil }

        var bitmap = [UInt8](repeating: 0, count: 4)
        let context = CIContext(options: [.workingColorSpace: NSNull()])
        context.render(
            output,
            toBitmap: &bitmap,
            rowBytes: 4,
            bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8,
            colorSpace: CGColorSpaceCreateDeviceRGB()
        )
        let color = UIColor(
            red: CGFloat(bitmap[0]) / 255,
            green: CGFloat(bitmap[1]) / 255,
            blue: CGFloat(bitmap[2]) / 255,
            alpha: 1
        )
        var h: CGFloat = 0
        var s: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        guard color.getHue(&h, saturation: &s, brightness: &b, alpha: &a), s > 0.06, b > 0.05 else {
            return nil
        }
        return Double(h)
    }
}
