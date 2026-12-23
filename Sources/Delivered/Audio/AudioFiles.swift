import Foundation

/// Where audio files live, and how to protect them.
/// The database stores only the file name; the folder itself is stable
/// inside the app's sandbox (Documents/Memos), which is included in the
/// phone's encrypted backups.
enum AudioFiles {
    static var directory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Memos", isDirectory: true)
    }

    static func url(for fileName: String) -> URL {
        directory.appendingPathComponent(fileName)
    }

    static func newFileName() -> String {
        "\(UUID().uuidString).m4a"
    }

    static func prepareDirectory() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    /// Encrypt at rest. `completeUnlessOpen` keeps a file unreadable while the
    /// phone is locked — except to a recorder that already has it open, so a
    /// memo started before locking can still be written.
    static func protect(_ url: URL) {
        try? FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.completeUnlessOpen],
            ofItemAtPath: url.path
        )
    }
}
