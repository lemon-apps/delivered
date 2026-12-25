import SwiftUI

/// Three softly pulsing dots while on-device transcription is running.
struct TranscribingIndicator: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.28)) { context in
            let tick = reduceMotion
                ? 0
                : Int(context.date.timeIntervalSinceReferenceDate / 0.28)
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { index in
                    let active = tick % 3 == index
                    Circle()
                        .fill(Color.secondary)
                        .frame(width: 6, height: 6)
                        .opacity(active ? 1 : 0.3)
                        .scaleEffect(active ? 1.15 : 1)
                }
            }
            .frame(height: 18)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Transcribing")
    }
}
