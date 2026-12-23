import Compression
import Foundation

/// A small ZIP writer and reader, enough for Delivered's backups.
///
/// Writing uses no compression ("stored"): audio is already compressed and the
/// text is tiny, so this keeps the code simple and the files universal.
/// Reading also accepts deflate, in case someone edits an export with a
/// desktop zip tool and saves it again.
enum ZipArchive {
    struct Entry {
        let name: String
        let data: Data
    }

    enum ZipError: LocalizedError {
        case corrupt(String)
        case unsupported(String)

        var errorDescription: String? {
            switch self {
            case .corrupt(let reason): return "The file isn’t a readable zip archive (\(reason))."
            case .unsupported(let reason): return reason
            }
        }
    }

    // MARK: - Writing

    static func makeArchive(entries: [Entry]) -> Data {
        var archive = Data()
        var directory = Data()
        let (time, date) = dosTimestamp(Date())

        for entry in entries {
            let name = Array(entry.name.utf8)
            let crc = crc32(entry.data)
            let size = UInt32(entry.data.count)
            let offset = UInt32(archive.count)

            // Local file header
            archive.appendLE(UInt32(0x0403_4B50))
            archive.appendLE(UInt16(20))            // version needed
            archive.appendLE(UInt16(0x0800))        // UTF-8 names
            archive.appendLE(UInt16(0))             // method: stored
            archive.appendLE(time)
            archive.appendLE(date)
            archive.appendLE(crc)
            archive.appendLE(size)                  // compressed size
            archive.appendLE(size)                  // uncompressed size
            archive.appendLE(UInt16(name.count))
            archive.appendLE(UInt16(0))             // extra length
            archive.append(contentsOf: name)
            archive.append(entry.data)

            // Central directory record
            directory.appendLE(UInt32(0x0201_4B50))
            directory.appendLE(UInt16(0x031E))      // made by: Unix, 3.0
            directory.appendLE(UInt16(20))
            directory.appendLE(UInt16(0x0800))
            directory.appendLE(UInt16(0))
            directory.appendLE(time)
            directory.appendLE(date)
            directory.appendLE(crc)
            directory.appendLE(size)
            directory.appendLE(size)
            directory.appendLE(UInt16(name.count))
            directory.appendLE(UInt16(0))           // extra
            directory.appendLE(UInt16(0))           // comment
            directory.appendLE(UInt16(0))           // disk start
            directory.appendLE(UInt16(0))           // internal attributes
            directory.appendLE(UInt32(0o100644) << 16) // external attributes: -rw-r--r--
            directory.appendLE(offset)
            directory.append(contentsOf: name)
        }

        let directoryOffset = UInt32(archive.count)
        archive.append(directory)
        let count = UInt16(entries.count)

        // End of central directory
        archive.appendLE(UInt32(0x0605_4B50))
        archive.appendLE(UInt16(0))                 // this disk
        archive.appendLE(UInt16(0))                 // disk with directory
        archive.appendLE(count)
        archive.appendLE(count)
        archive.appendLE(UInt32(directory.count))
        archive.appendLE(directoryOffset)
        archive.appendLE(UInt16(0))                 // comment length

        return archive
    }

    // MARK: - Reading

    static func read(_ archive: Data) throws -> [String: Data] {
        let bytes = [UInt8](archive)
        guard let end = findEndOfDirectory(in: bytes) else {
            throw ZipError.corrupt("no end-of-directory record")
        }

        let count = Int(readUInt16(bytes, end + 10))
        let directoryOffset = Int(readUInt32(bytes, end + 16))
        var position = directoryOffset
        var files: [String: Data] = [:]

        for _ in 0..<count {
            guard position + 46 <= bytes.count, readUInt32(bytes, position) == 0x0201_4B50 else {
                throw ZipError.corrupt("bad directory record")
            }
            let method = readUInt16(bytes, position + 10)
            let compressedSize = Int(readUInt32(bytes, position + 20))
            let uncompressedSize = Int(readUInt32(bytes, position + 24))
            let nameLength = Int(readUInt16(bytes, position + 28))
            let extraLength = Int(readUInt16(bytes, position + 30))
            let commentLength = Int(readUInt16(bytes, position + 32))
            let localOffset = Int(readUInt32(bytes, position + 42))

            let nameStart = position + 46
            guard nameStart + nameLength <= bytes.count else { throw ZipError.corrupt("bad file name") }
            let name = String(decoding: bytes[nameStart..<(nameStart + nameLength)], as: UTF8.self)
            position = nameStart + nameLength + extraLength + commentLength

            guard localOffset + 30 <= bytes.count, readUInt32(bytes, localOffset) == 0x0403_4B50 else {
                throw ZipError.corrupt("bad local header")
            }
            let localNameLength = Int(readUInt16(bytes, localOffset + 26))
            let localExtraLength = Int(readUInt16(bytes, localOffset + 28))
            let dataStart = localOffset + 30 + localNameLength + localExtraLength
            guard dataStart + compressedSize <= bytes.count else {
                throw ZipError.corrupt("file data is cut off")
            }

            let raw = Data(bytes[dataStart..<(dataStart + compressedSize)])
            switch method {
            case 0:
                files[name] = raw
            case 8:
                files[name] = try inflate(raw, expectedSize: uncompressedSize)
            default:
                throw ZipError.unsupported("This archive uses a compression method Delivered can’t read (method \(method)). Save it with no compression and try again.")
            }
        }
        return files
    }

    private static func findEndOfDirectory(in bytes: [UInt8]) -> Int? {
        guard bytes.count >= 22 else { return nil }
        let lowest = max(0, bytes.count - 22 - 65_535)
        var index = bytes.count - 22
        while index >= lowest {
            if readUInt32(bytes, index) == 0x0605_4B50 { return index }
            index -= 1
        }
        return nil
    }

    private static func inflate(_ data: Data, expectedSize: Int) throws -> Data {
        if expectedSize == 0 { return Data() }
        var output = Data(count: expectedSize)
        let written = output.withUnsafeMutableBytes { destination in
            data.withUnsafeBytes { source in
                compression_decode_buffer(
                    destination.bindMemory(to: UInt8.self).baseAddress!,
                    expectedSize,
                    source.bindMemory(to: UInt8.self).baseAddress!,
                    data.count,
                    nil,
                    COMPRESSION_ZLIB
                )
            }
        }
        guard written == expectedSize else {
            throw ZipError.corrupt("could not decompress a file")
        }
        return output
    }

    // MARK: - Bytes and checksums

    private static let crcTable: [UInt32] = (0..<256).map { value in
        var c = UInt32(value)
        for _ in 0..<8 {
            c = (c & 1) != 0 ? 0xEDB8_8320 ^ (c >> 1) : c >> 1
        }
        return c
    }

    private static func crc32(_ data: Data) -> UInt32 {
        var c: UInt32 = 0xFFFF_FFFF
        data.withUnsafeBytes { buffer in
            for byte in buffer.bindMemory(to: UInt8.self) {
                c = crcTable[Int((c ^ UInt32(byte)) & 0xFF)] ^ (c >> 8)
            }
        }
        return c ^ 0xFFFF_FFFF
    }

    private static func dosTimestamp(_ date: Date) -> (time: UInt16, date: UInt16) {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let year = max(1980, min(2107, parts.year ?? 1980))
        let time = UInt16((parts.hour ?? 0) << 11 | (parts.minute ?? 0) << 5 | (parts.second ?? 0) / 2)
        let day = UInt16((year - 1980) << 9 | (parts.month ?? 1) << 5 | (parts.day ?? 1))
        return (time, day)
    }

    private static func readUInt16(_ bytes: [UInt8], _ offset: Int) -> UInt16 {
        UInt16(bytes[offset]) | UInt16(bytes[offset + 1]) << 8
    }

    private static func readUInt32(_ bytes: [UInt8], _ offset: Int) -> UInt32 {
        UInt32(bytes[offset])
            | UInt32(bytes[offset + 1]) << 8
            | UInt32(bytes[offset + 2]) << 16
            | UInt32(bytes[offset + 3]) << 24
    }
}

private extension Data {
    mutating func appendLE(_ value: UInt16) {
        append(UInt8(value & 0xFF))
        append(UInt8(value >> 8))
    }

    mutating func appendLE(_ value: UInt32) {
        append(UInt8(value & 0xFF))
        append(UInt8((value >> 8) & 0xFF))
        append(UInt8((value >> 16) & 0xFF))
        append(UInt8((value >> 24) & 0xFF))
    }
}
