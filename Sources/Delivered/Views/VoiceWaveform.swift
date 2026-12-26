import SwiftUI

/// Deterministic waveform for a voice memo. Played bars are solid white;
/// unplayed bars are translucent. Drag to scrub; VoiceOver can adjust it.
struct PlaybackWaveform: View {
    let seed: UUID
    let progress: Double
    let duration: TimeInterval
    let onScrub: (Double) -> Void

    @Environment(\.appTheme) private var theme
    @State private var dragProgress: Double?
    private let barCount = 28

    private var heights: [CGFloat] {
        WaveformHeights.heights(seed: seed, count: barCount)
    }

    private var displayedProgress: Double {
        min(max(dragProgress ?? progress, 0), 1)
    }

    var body: some View {
        GeometryReader { geo in
            let bars = heights
            let spacing: CGFloat = 2
            let barWidth = max(1.5, (geo.size.width - spacing * CGFloat(barCount - 1)) / CGFloat(barCount))
            HStack(alignment: .center, spacing: spacing) {
                ForEach(Array(bars.enumerated()), id: \.offset) { index, height in
                    Capsule(style: .continuous)
                        .fill(
                            theme.bubbleForegroundColor.opacity(
                                Double(index) < displayedProgress * Double(barCount) ? 1.0 : 0.38
                            )
                        )
                        .frame(width: barWidth, height: max(3, geo.size.height * height))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .contentShape(Rectangle())
            .simultaneousGesture(
                SpatialTapGesture()
                    .onEnded { value in
                        let fraction = min(max(value.location.x / max(geo.size.width, 1), 0), 1)
                        onScrub(fraction)
                    }
            )
            .gesture(
                // Require a little movement so a stationary long press belongs
                // to the bubble's context menu (and its native haptic), while
                // taps seek and drags still scrub.
                DragGesture(minimumDistance: 8)
                    .onChanged { value in
                        let fraction = min(max(value.location.x / max(geo.size.width, 1), 0), 1)
                        dragProgress = fraction
                        onScrub(fraction)
                    }
                    .onEnded { value in
                        let fraction = min(max(value.location.x / max(geo.size.width, 1), 0), 1)
                        onScrub(fraction)
                        dragProgress = nil
                    }
            )
        }
        .frame(height: 24)
        .animation(.linear(duration: 0.08), value: progress)
        .accessibilityElement()
        .accessibilityLabel("Playback position")
        .accessibilityValue("\(durationText(displayedProgress * duration)) of \(durationText(duration))")
        .accessibilityAdjustableAction { direction in
            let step = 0.05
            switch direction {
            case .increment:
                onScrub(min(1, displayedProgress + step))
            case .decrement:
                onScrub(max(0, displayedProgress - step))
            @unknown default:
                break
            }
        }
    }
}

/// Scrolling live bars while recording, fed by AVAudioRecorder metering.
struct RecordingWaveform: View {
    @Environment(\.appTheme) private var theme
    let levels: [Double]
    var barCount: Int = 16

    var body: some View {
        HStack(alignment: .center, spacing: 1.8) {
            ForEach(0..<barCount, id: \.self) { index in
                let start = max(0, levels.count - barCount)
                let sampleIndex = start + index
                let level = sampleIndex < levels.count ? levels[sampleIndex] : 0
                let height = max(0.14, min(1, level))
                Capsule(style: .continuous)
                    .fill(theme.accentColor.opacity(level > 0 ? 0.95 : 0.35))
                    .frame(width: 2.2, height: max(3, 22 * CGFloat(height)))
            }
        }
        .frame(width: 64, height: 22, alignment: .center)
        .animation(.easeOut(duration: 0.08), value: levels)
        .accessibilityHidden(true)
    }
}

enum WaveformHeights {
    /// Stable pseudo-random bar heights derived from the message UUID, shaped
    /// a little taller toward the middle so it reads like a spoken memo.
    static func heights(seed: UUID, count: Int) -> [CGFloat] {
        var state: UInt64 = 1469598103934665603
        for byte in seed.uuidString.utf8 {
            state = (state ^ UInt64(byte)) &* 1099511628211
        }

        var result: [CGFloat] = []
        var previous: CGFloat = 0.5
        let denominator = Double(max(count - 1, 1))
        for index in 0..<count {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            let random = CGFloat((state >> 33) & 0xFFFF) / CGFloat(0xFFFF)
            let position = Double(index) / denominator
            let envelope = 0.58 + 0.42 * sin(position * .pi)
            let mixed = 0.55 * random + 0.45 * previous
            let value = (0.34 + 0.66 * mixed) * CGFloat(envelope) + 0.12
            result.append(min(1, max(0.2, value)))
            previous = random
        }
        return result
    }
}
