import SwiftUI

/// Our own colours. The bubble is a soft, dusty iris — deliberately not
/// iMessage blue or green so the app has its own calm identity.
enum Palette {
    static let bubble = Color(red: 0.43, green: 0.45, blue: 0.72)
    static let onBubble = Color.white
}

/// "0:07" — minutes and seconds.
func durationText(_ seconds: TimeInterval) -> String {
    let total = max(0, Int(seconds.rounded(.down)))
    return String(format: "%d:%02d", total / 60, total % 60)
}
