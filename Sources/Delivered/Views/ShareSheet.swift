import SwiftUI
import UIKit

/// Presents the system share sheet for a file URL, which includes
/// "Save to Files", AirDrop, Mail and everything else the phone offers.
struct ShareSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
