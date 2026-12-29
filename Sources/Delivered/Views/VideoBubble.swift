import SwiftUI

/// A recorded video bubble with a poster frame, playback, and collapsible transcript.
struct VideoBubble: View {
    let message: Message
    let fileName: String
    let isTranscribing: Bool
    let noAudioDetected: Bool
    let onOpen: () -> Void
    let onCopy: () -> Void
    let onSelect: () -> Void
    let onRemind: () -> Void
    let onDelete: () -> Void

    @Environment(\.appTheme) private var theme
    @State private var isExpanded = true

    private var transcript: String? {
        guard let text = message.transcript?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else { return nil }
        return text
    }

    private var timeText: String {
        message.createdAt.formatted(date: .omitted, time: .shortened)
    }

    private var accessibilityValueText: String {
        "\(durationText(message.duration)), \(timeText)"
    }

    private var size: CGSize {
        let maxWidth: CGFloat = 240
        let maxHeight: CGFloat = 300
        let aspect = max(message.videoAspectRatio, 0.05)
        var width = maxWidth
        var height = width / aspect
        if height > maxHeight {
            height = maxHeight
            width = height * aspect
        }
        return CGSize(width: max(72, width), height: max(72, height))
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            ZStack(alignment: .topTrailing) {
                thumbnailCard
                transcriptToggle
            }
            .contextMenu { contextMenuItems }

            if isExpanded {
                transcriptPanel
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private var thumbnailCard: some View {
        ZStack {
            VideoThumbnail(fileName: fileName)
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(.white.opacity(0.35), lineWidth: 0.8)
            Image(systemName: "play.circle.fill")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: 6, y: 2)
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(alignment: .bottomLeading) {
            badge(durationText(message.duration)).padding(8)
        }
        .overlay(alignment: .bottomTrailing) {
            badge(timeText).padding(8)
        }
        .shadow(color: .black.opacity(0.14), radius: 9, y: 3)
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .onTapGesture(perform: onOpen)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Video")
        .accessibilityValue(accessibilityValueText)
        .accessibilityHint("Opens full screen")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onOpen() }
    }

    private var transcriptToggle: some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) {
                isExpanded.toggle()
            }
        } label: {
            Image(systemName: "chevron.down")
                .font(.caption2.weight(.semibold))
                .rotationEffect(.degrees(isExpanded ? 180 : 0))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(.black.opacity(0.42), in: Circle())
                .padding(8)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Transcript")
        .accessibilityValue(isExpanded ? "Shown" : "Hidden")
        .accessibilityHint("Double tap to show or hide the transcript")
    }

    @ViewBuilder
    private var contextMenuItems: some View {
        Button(action: onCopy) {
            Label(transcript == nil ? "Copy Video" : "Copy Transcript", systemImage: "doc.on.doc")
        }
        .tint(.primary)

        Button(action: onRemind) {
            Label(message.hasUpcomingReminder ? "Edit Reminder" : "Remind", systemImage: "bell")
        }
        .tint(.primary)

        Button(action: onSelect) {
            Label("Select", systemImage: "checkmark.circle")
        }
        .tint(.primary)

        Button(role: .destructive, action: onDelete) {
            Label("Delete Video", systemImage: "trash")
        }
        .tint(.red)
    }

    @ViewBuilder
    private var transcriptContent: some View {
        if let transcript {
            Text(transcript)
                .foregroundStyle(theme.textColor)
        } else if isTranscribing {
            TranscribingIndicator()
        } else if noAudioDetected {
            Text("No audio detected")
                .foregroundStyle(theme.mutedTextColor)
        } else {
            Text("No transcript yet.")
                .foregroundStyle(theme.mutedTextColor)
        }
    }

    private var transcriptPanel: some View {
        transcriptContent
            .themeFont(.subheadline)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: 310, alignment: .leading)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contextMenu {
                if transcript != nil {
                    Button(action: onCopy) {
                        Label("Copy Transcript", systemImage: "doc.on.doc")
                    }
                    .tint(.primary)
                }
                Button(action: onRemind) {
                    Label(message.hasUpcomingReminder ? "Edit Reminder" : "Remind", systemImage: "bell")
                }
                .tint(.primary)
                Button(action: onSelect) {
                    Label("Select", systemImage: "checkmark.circle")
                }
                .tint(.primary)
                Button(role: .destructive, action: onDelete) {
                    Label("Delete Video", systemImage: "trash")
                }
                .tint(.red)
            }
    }

    private func badge(_ text: String) -> some View {
        Text(text)
            .themeFont(.caption2, weight: .medium)
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 3.5)
            .background(.black.opacity(0.5), in: Capsule())
    }
}
