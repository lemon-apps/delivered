import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// The whole settings sheet: Backup (export, restore) and About.
struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var isExporting = false
    @State private var exportFile: ExportedFile?
    @State private var isImporting = false
    @State private var notice: Notice?
    @AppStorage(LinkPreviewSettings.enabledKey) private var linkPreviewsEnabled = LinkPreviewSettings.defaultEnabled

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Link Previews", isOn: $linkPreviewsEnabled)
                        .tint(Palette.bubble)
                } header: {
                    Text("Links")
                } footer: {
                    Text("When on, Delivered fetches the title, description and image for a link you send, directly from that website. No Delivered server, no accounts, no cookies; previews stay on this iPhone. Turn off to send links as plain text.")
                }

                Section {
                    Button {
                        exportEverything()
                    } label: {
                        HStack(spacing: 12) {
                            Label("Export Everything", systemImage: "square.and.arrow.up")
                            if isExporting {
                                Spacer()
                                ProgressView()
                            }
                        }
                    }
                    .disabled(isExporting)

                    Button {
                        isImporting = true
                    } label: {
                        Label("Restore from Export", systemImage: "square.and.arrow.down")
                    }
                } header: {
                    Text("Backup")
                } footer: {
                    Text("Export saves a zip with your voice memos, videos, transcripts, messages, photos, people, conversation themes, reminders, link previews and checklists, plus a readable index. Restoring adds anything missing and never deletes what’s on this phone.")
                }

                Section("About") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Delivered")
                            .themeFont(.headline)
                        Text("A private place to say things to someone who isn’t replying. No accounts, no servers, no analytics, no AI. Your words, photos and videos stay on this iPhone.")
                            .themeFont(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)

                    HStack {
                        Text("Version")
                        Spacer()
                        Text(versionText)
                            .foregroundStyle(.secondary)
                    }
                }

                Section {
                    Link(destination: URL(string: "https://lemon-apps.github.io/support/")!) {
                        Label("Support", systemImage: "questionmark.circle")
                    }

                    Link(destination: URL(string: "https://lemon-apps.github.io/privacy/")!) {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }

                    Link(destination: URL(string: "https://github.com/lemon-apps/delivered")!) {
                        Label("Source Code", systemImage: "chevron.left.forwardslash.chevron.right")
                    }
                } header: {
                    Text("Help & Privacy")
                } footer: {
                    Text("Opens in Safari. Link Previews are the only feature that contacts the web.")
                }
            }
            .scrollContentBackground(.hidden)
            .background {
                DeliveredBackground()
                    .ignoresSafeArea()
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(.primary)
                        .tint(.primary)
                }
            }
            .sheet(item: $exportFile) { file in
                ShareSheet(url: file.url)
                    .presentationDetents([.medium, .large])
            }
            .fileImporter(
                isPresented: $isImporting,
                allowedContentTypes: [.zip],
                allowsMultipleSelection: false
            ) { result in
                handleImport(result)
            }
            .alert(
                notice?.title ?? "",
                isPresented: noticeIsPresented,
                presenting: notice
            ) { _ in
                Button("OK", role: .cancel) {}
            } message: { notice in
                Text(notice.message)
            }
        }
        .interactiveDismissDisabled(isExporting)
    }

    private var noticeIsPresented: Binding<Bool> {
        Binding(
            get: { notice != nil },
            set: { if !$0 { notice = nil } }
        )
    }

    private var versionText: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    private func exportEverything() {
        isExporting = true
        Task { @MainActor in
            defer { isExporting = false }
            do {
                let url = try BackupService.export(from: context)
                exportFile = ExportedFile(url: url)
            } catch {
                notice = Notice(title: "Export Failed", message: error.localizedDescription)
            }
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            if (error as NSError).code != NSUserCancelledError {
                notice = Notice(title: "Couldn’t Open That File", message: error.localizedDescription)
            }
        case .success(let urls):
            guard let url = urls.first else { return }
            do {
                let summary = try BackupService.importArchive(from: url, into: context)
                notice = Notice(title: summary.title, message: summary.message)
            } catch {
                notice = Notice(title: "Restore Failed", message: error.localizedDescription)
            }
        }
    }
}

private struct ExportedFile: Identifiable {
    let id = UUID()
    let url: URL
}

private struct Notice: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}
