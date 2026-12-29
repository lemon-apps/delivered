import AVFoundation
import AVKit
import SwiftUI

struct VideoViewerItem: Identifiable {
    let id: UUID
    let fileName: String
}

/// Full-screen player with the standard iOS playback controls.
struct VideoPlayerView: View {
    let fileName: String

    @Environment(\.dismiss) private var dismiss
    @State private var player = AVPlayer()
    @State private var didLoad = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VideoPlayer(player: player)
                .ignoresSafeArea()
                .accessibilityLabel("Video player")

            VStack {
                HStack {
                    Spacer()
                    Button {
                        player.pause()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 42, height: 42)
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay {
                                Circle().strokeBorder(.white.opacity(0.2), lineWidth: 0.6)
                            }
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close")
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)

                Spacer()
            }
        }
        .statusBarHidden(true)
        .onAppear {
            let url = VideoFiles.url(for: fileName)
            guard FileManager.default.fileExists(atPath: url.path) else { return }
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
            try? AVAudioSession.sharedInstance().setActive(true)
            player.replaceCurrentItem(with: AVPlayerItem(url: url))
            player.play()
            didLoad = true
        }
        .onDisappear {
            player.pause()
            player.replaceCurrentItem(with: nil)
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}
