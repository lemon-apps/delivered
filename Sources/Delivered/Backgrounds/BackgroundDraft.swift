import Foundation

/// Editing copy of a thread background. A newly picked photo lives in memory
/// (`photoData`) until the person is saved, so cancelling leaves no stray files.
struct BackgroundDraft: Equatable {
    var background: ThreadBackground?
    var photoData: Data?
    /// Changes whenever `photoData` is replaced, so previews reload the right image.
    var photoID: UUID?
    /// True once the person picks a replacement photo in this editing session.
    var photoChanged = false

    init(
        background: ThreadBackground? = nil,
        photoData: Data? = nil,
        photoID: UUID? = nil,
        photoChanged: Bool = false
    ) {
        self.background = background
        self.photoData = photoData
        self.photoID = photoID
        self.photoChanged = photoChanged
    }

    static func loaded(from background: ThreadBackground?) -> BackgroundDraft {
        var draft = BackgroundDraft(background: background)
        if let background, background.kind == .photo,
           let fileName = background.photoFileName,
           let data = BackgroundFiles.data(for: fileName) {
            draft.photoData = data
            draft.photoID = UUID()
        }
        return draft
    }

    var hasPhoto: Bool {
        photoData != nil || (background?.kind == .photo && background?.hasUsablePhoto == true)
    }
}
