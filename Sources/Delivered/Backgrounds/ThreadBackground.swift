import Foundation
import SwiftUI

/// A per-thread background chosen in Edit Person.
///
/// Stored as JSON in `Contact.backgroundData` so it stays one small optional
/// blob in SwiftData (CloudKit-friendly) and travels with exports.
///
/// Color backgrounds are deliberately simple: one hue, one Flat → Rich
/// gradient amount, and one Light → Dark tone. Older saves (and v3 exports)
/// that used finish/depth/vibrance decode into these two sliders.
struct ThreadBackground: Codable, Equatable, Hashable {
    enum Kind: String, Codable, Hashable {
        case color
        case motion
        case photo
    }

    var kind: Kind
    /// Color backgrounds: 0...1 hue.
    var hue: Double
    /// Color backgrounds: 0 = flat colour, 1 = full gradient with glows.
    var gradient: Double
    /// Color backgrounds: 0 = light, 1 = dark.
    var tone: Double
    /// Motion backgrounds: `MotionEffect.rawValue`.
    var effectID: String
    /// Photo backgrounds: file in `BackgroundFiles.directory` plus dim (0...1) and blur (pt).
    var photoFileName: String?
    var photoDim: Double
    var photoBlur: Double

    init(
        kind: Kind,
        hue: Double = 0.60,
        gradient: Double = 0.55,
        tone: Double = 0.45,
        effectID: String = MotionEffect.snowfall.rawValue,
        photoFileName: String? = nil,
        photoDim: Double = 0.25,
        photoBlur: Double = 0
    ) {
        self.kind = kind
        self.hue = ThreadBackground.wrapHue(hue)
        self.gradient = ThreadBackground.clamp01(gradient)
        self.tone = ThreadBackground.clamp01(tone)
        self.effectID = effectID
        self.photoFileName = photoFileName
        self.photoDim = ThreadBackground.clamp01(photoDim)
        self.photoBlur = min(max(photoBlur, 0), 30)
    }

    private enum CodingKeys: String, CodingKey {
        case kind, hue, gradient, tone, effectID, photoFileName, photoDim, photoBlur
    }

    /// Finish/depth/vibrance from the pre-v4 format, kept only for reading.
    private enum LegacyKeys: String, CodingKey {
        case finish, depth, vibrance
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        kind = try container.decode(Kind.self, forKey: .kind)
        hue = ThreadBackground.wrapHue(try container.decodeIfPresent(Double.self, forKey: .hue) ?? 0.60)

        if let gradient = try container.decodeIfPresent(Double.self, forKey: .gradient) {
            self.gradient = ThreadBackground.clamp01(gradient)
        } else {
            // Map the old finish chips onto the Flat → Rich slider.
            let legacy = try? decoder.container(keyedBy: LegacyKeys.self)
            let finish = legacy.flatMap { try? $0.decodeIfPresent(String.self, forKey: .finish) }
            var mapped: Double
            switch finish {
            case "fade": mapped = 0.55
            case "mist": mapped = 0.65
            case "dusk": mapped = 0.72
            case "mesh": mapped = 1.0
            default: mapped = 0.35 // glow and anything unrecognized
            }
            if let vibrance = legacy.flatMap({ try? $0.decodeIfPresent(Double.self, forKey: .vibrance) }) {
                mapped += (vibrance - 0.5) * 0.30
            }
            self.gradient = ThreadBackground.clamp01(mapped)
        }

        let legacy = try? decoder.container(keyedBy: LegacyKeys.self)
        let legacyDepth = legacy.flatMap { try? $0.decodeIfPresent(Double.self, forKey: .depth) }
        tone = ThreadBackground.clamp01(try container.decodeIfPresent(Double.self, forKey: .tone) ?? (legacyDepth ?? 0.45))

        effectID = try container.decodeIfPresent(String.self, forKey: .effectID) ?? MotionEffect.snowfall.rawValue
        photoFileName = try container.decodeIfPresent(String.self, forKey: .photoFileName)
        photoDim = ThreadBackground.clamp01(try container.decodeIfPresent(Double.self, forKey: .photoDim) ?? 0.25)
        photoBlur = min(max(try container.decodeIfPresent(Double.self, forKey: .photoBlur) ?? 0, 0), 30)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(kind, forKey: .kind)
        try container.encode(hue, forKey: .hue)
        try container.encode(gradient, forKey: .gradient)
        try container.encode(tone, forKey: .tone)
        try container.encode(effectID, forKey: .effectID)
        try container.encodeIfPresent(photoFileName, forKey: .photoFileName)
        try container.encode(photoDim, forKey: .photoDim)
        try container.encode(photoBlur, forKey: .photoBlur)
    }

    // MARK: - Builders

    static func color(hue: Double, gradient: Double, tone: Double) -> ThreadBackground {
        ThreadBackground(kind: .color, hue: hue, gradient: gradient, tone: tone)
    }

    static func motion(_ effect: MotionEffect) -> ThreadBackground {
        ThreadBackground(kind: .motion, effectID: effect.rawValue)
    }

    static func photo(fileName: String? = nil, dim: Double = 0.25, blur: Double = 0) -> ThreadBackground {
        ThreadBackground(kind: .photo, photoFileName: fileName, photoDim: dim, photoBlur: blur)
    }

    var effect: MotionEffect? {
        guard kind == .motion else { return nil }
        return MotionEffect(rawValue: effectID) ?? .snowfall
    }

    var hasUsablePhoto: Bool {
        kind == .photo && photoFileName.map(BackgroundFiles.exists) == true
    }

    /// A short human phrase for the Markdown index in an export.
    var summary: String {
        switch kind {
        case .color:
            return "Custom color"
        case .motion:
            return effect?.title ?? "Animated"
        case .photo:
            return "Custom photo"
        }
    }

    // MARK: - Helpers

    private static func clamp01(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }

    static func wrapHue(_ value: Double) -> Double {
        let wrapped = value.truncatingRemainder(dividingBy: 1)
        return wrapped < 0 ? wrapped + 1 : wrapped
    }
}
