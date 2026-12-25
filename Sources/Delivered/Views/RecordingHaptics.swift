import UIKit

/// Light Taptic Engine feedback for the voice-memo controls.
/// The generator is prepared ahead of time so the tap feels immediate.
@MainActor
final class RecordingHaptics {
    static let shared = RecordingHaptics()

    private let generator = UIImpactFeedbackGenerator(style: .light)

    private init() {}

    func prepare() {
        generator.prepare()
    }

    func impact(intensity: CGFloat = 0.7) {
        generator.impactOccurred(intensity: intensity)
        generator.prepare()
    }
}
