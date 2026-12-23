import Foundation

/// One voice memo: an audio file on this phone plus when it was recorded.
/// For now memos live in memory for the life of the app; Milestone 3 saves them.
struct Memo: Identifiable {
    let id = UUID()
    let url: URL
    let duration: TimeInterval
    let createdAt: Date
}
