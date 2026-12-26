import Foundation
import SwiftUI

/// The gradient recipe used for a customizable colour background.
enum BackgroundFinish: String, Codable, CaseIterable, Identifiable, Hashable {
    case glow
    case fade
    case dusk
    case mist
    case mesh

    var id: String { rawValue }

    var title: String {
        switch self {
        case .glow: return "Glow"
        case .fade: return "Fade"
        case .dusk: return "Dusk"
        case .mist: return "Mist"
        case .mesh: return "Mesh"
        }
    }
}

/// A per-thread background chosen in Edit Person.
///
/// Stored as JSON in `Contact.backgroundData` so it stays one small optional
/// blob in SwiftData (CloudKit-friendly) and travels with exports.
struct ThreadBackground: Codable, Equatable, Hashable {
    enum Kind: String, Codable, Hashable {
        case color
        case motion
        case photo
    }

    var kind: Kind
    /// Colour backgrounds: 0...1 hue, finish recipe, depth (airy → deep) and calm → vivid.
    var hue: Double
    var finish: BackgroundFinish
    var depth: Double
    var vibrance: Double
    /// Motion backgrounds: `MotionEffect.rawValue`.
    var effectID: String
    /// Photo backgrounds: file in `BackgroundFiles.directory` plus dim (0...1) and blur (pt).
    var photoFileName: String?
    var photoDim: Double
    var photoBlur: Double

    init(
        kind: Kind,
        hue: Double = 0.60,
        finish: BackgroundFinish = .glow,
        depth: Double = 0.45,
        vibrance: Double = 0.5,
        effectID: String = MotionEffect.snowfall.rawValue,
        photoFileName: String? = nil,
        photoDim: Double = 0.25,
        photoBlur: Double = 0
    ) {
        self.kind = kind
        self.hue = Self.wrapHue(hue)
        self.finish = finish
        self.depth = Self.clamp01(depth)
        self.vibrance = Self.clamp01(vibrance)
        self.effectID = effectID
        self.photoFileName = photoFileName
        self.photoDim = Self.clamp01(photoDim)
        self.photoBlur = min(max(photoBlur, 0), 30)
    }

    private enum CodingKeys: String, CodingKey {
        case kind, hue, finish, depth, vibrance, effectID, photoFileName, photoDim, photoBlur
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        kind = try container.decode(Kind.self, forKey: .kind)
        hue = Self.wrapHue(try container.decodeIfPresent(Double.self, forKey: .hue) ?? 0.60)
        finish = try container.decodeIfPresent(BackgroundFinish.self, forKey: .finish) ?? .glow
        depth = Self.clamp01(try container.decodeIfPresent(Double.self, forKey: .depth) ?? 0.45)
        vibrance = Self.clamp01(try container.decodeIfPresent(Double.self, forKey: .vibrance) ?? 0.5)
        effectID = try container.decodeIfPresent(String.self, forKey: .effectID) ?? MotionEffect.snowfall.rawValue
        photoFileName = try container.decodeIfPresent(String.self, forKey: .photoFileName)
        photoDim = Self.clamp01(try container.decodeIfPresent(Double.self, forKey: .photoDim) ?? 0.25)
        photoBlur = min(max(try container.decodeIfPresent(Double.self, forKey: .photoBlur) ?? 0, 0), 30)
    }

    // MARK: - Builders

    static func color(
        hue: Double,
        finish: BackgroundFinish,
        depth: Double,
        vibrance: Double
    ) -> ThreadBackground {
        ThreadBackground(kind: .color, hue: hue, finish: finish, depth: depth, vibrance: vibrance)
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
            return "\(finish.title) colour"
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
