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

    /// New recordings use PCM WAV so an interrupted or killed session can
    /// always be repaired from the raw samples. Combined memos stay .m4a.
    static func newRecordingFileName() -> String {
        "\(UUID().uuidString).wav"
    }

    /// Fixes a WAV whose RIFF/data sizes were never written (for example after
    /// the app was killed mid-recording), and trims a dangling odd byte.
    /// Returns true when the file is a WAV with at least some audio data.
    @discardableResult
    static func repairWAVIfNeeded(_ url: URL) -> Bool {
        guard let handle = try? FileHandle(forUpdating: url) else { return false }
        defer { try? handle.close() }
        guard let fileSize = try? handle.seekToEnd(), fileSize > 44 else { return false }
        let maxHeader = min(fileSize, 65_536)
        guard (try? handle.seek(toOffset: 0)) != nil,
              let headerData = try? handle.read(upToCount: Int(maxHeader)),
              headerData.count >= 12 else { return false }
        let header = [UInt8](headerData)
        guard String(bytes: header[0..<4], encoding: .ascii) == "RIFF",
              String(bytes: header[8..<12], encoding: .ascii) == "WAVE" else { return false }

        func uint32(at offset: Int) -> UInt32 {
            UInt32(header[offset])
                | (UInt32(header[offset + 1]) << 8)
                | (UInt32(header[offset + 2]) << 16)
                | (UInt32(header[offset + 3]) << 24)
        }
        func writeUInt32(_ value: UInt32, at offset: UInt64) {
            let bytes: [UInt8] = [
                UInt8(value & 0xFF),
                UInt8((value >> 8) & 0xFF),
                UInt8((value >> 16) & 0xFF),
                UInt8((value >> 24) & 0xFF),
            ]
            try? handle.seek(toOffset: offset)
            try? handle.write(contentsOf: Data(bytes))
        }

        var offset = 12
        var dataSizeOffset: Int?
        var dataStart: Int?
        while offset + 8 <= header.count {
            let id = String(bytes: header[offset..<offset + 4], encoding: .ascii)
            let size = Int(uint32(at: offset + 4))
            if id == "data" {
                dataSizeOffset = offset + 4
                dataStart = offset + 8
                break
            }
            let next = offset + 8 + size + (size & 1)
            guard next > offset, next <= header.count else { break }
            offset = next
        }
        guard let dataSizeOffset, let dataStart else { return false }
        let available = fileSize - UInt64(dataStart)
        guard available >= 2 else { return false }
        // Mono 16-bit PCM: trim a dangling half-sample.
        let audioBytes = available & ~1
        writeUInt32(UInt32(min(audioBytes, UInt64(UInt32.max))), at: UInt64(dataSizeOffset))
        writeUInt32(UInt32(min(fileSize - 8, UInt64(UInt32.max))), at: 4)
        try? handle.synchronize()
        return audioBytes >= 2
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
