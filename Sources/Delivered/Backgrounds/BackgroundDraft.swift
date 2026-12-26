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


/// The background ready to store, plus a newly written photo file (if any).
struct ResolvedBackgroundDraft {
    let background: ThreadBackground?
    let writtenFileName: String?
}

extension BackgroundDraft {
    /// Works out the background to store for a theme. A freshly picked photo
    /// is written into Backgrounds only now, so cancelling leaves no files.
    /// `existingFileName` is the photo file the saved theme already owned.
    func resolved(existingFileName: String?) -> ResolvedBackgroundDraft {
        guard var background else { return ResolvedBackgroundDraft(background: nil, writtenFileName: nil) }
        background.hue = ThreadBackground.wrapHue(background.hue)

        guard background.kind == .photo else {
            background.photoFileName = nil
            return ResolvedBackgroundDraft(background: background, writtenFileName: nil)
        }

        let reusable = existingFileName ?? background.photoFileName
        if !photoChanged, let reusable, BackgroundFiles.exists(reusable) {
            background.photoFileName = reusable
            return ResolvedBackgroundDraft(background: background, writtenFileName: nil)
        }

        if let data = photoData {
            do {
                try BackgroundFiles.prepareDirectory()
                let fileName = BackgroundFiles.newFileName()
                let url = BackgroundFiles.url(for: fileName)
                try data.write(to: url, options: .atomic)
                BackgroundFiles.protect(url)
                background.photoFileName = fileName
                return ResolvedBackgroundDraft(background: background, writtenFileName: fileName)
            } catch {
                // Fall through to an existing photo if there is one.
            }
        }

        if let reusable, BackgroundFiles.exists(reusable) {
            background.photoFileName = reusable
            return ResolvedBackgroundDraft(background: background, writtenFileName: nil)
        }

        // A photo background with no readable image is simply the default.
        return ResolvedBackgroundDraft(background: nil, writtenFileName: nil)
    }
}
