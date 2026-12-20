import Foundation

/// The undo history. Each Apply writes one journal file to Application Support/Sorted:
/// a header line, then one JSON line per action, appended as it happens so a crash can't lose history.
enum Journal {
    struct Header: Codable {
        let root: String
        let bookmark: Data?
    }

    private static let fm = FileManager.default

    static func read(_ file: URL) throws -> (Header, [JournalEntry]) {
        let lines = try Data(contentsOf: file).split(separator: UInt8(ascii: "\n"))
        guard let first = lines.first else { throw SortedError("The undo journal is empty.") }
        let decoder = JSONDecoder()
        return (try decoder.decode(Header.self, from: first),
                try lines.dropFirst().map { try decoder.decode(JournalEntry.self, from: $0) })
    }

    private static func folder() throws -> URL {
        let url = URL.applicationSupportDirectory.appending(path: "Sorted")
        try fm.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func startFile(root: URL) throws -> FileHandle {
        let name = String(format: "%.3f.jsonl", Date.now.timeIntervalSince1970)
        let url = try folder().appending(path: name)
        let header = Header(root: root.path, bookmark: try? root.bookmarkData(options: .withSecurityScope))
        try line(header).write(to: url)
        let handle = try FileHandle(forWritingTo: url)
        try handle.seekToEnd()
        return handle
    }

    /// Newest first, because file names start with a timestamp. Skips header-only files.
    static func journalFiles() -> [URL] {
        let files = (try? fm.contentsOfDirectory(at: folder(), includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "jsonl" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
            .filter { ((try? Data(contentsOf: $0))?.split(separator: UInt8(ascii: "\n"), maxSplits: 1).count ?? 0) > 1 }
    }

    static func latestFile() -> URL? { journalFiles().first }

    static func line(_ value: some Encodable) throws -> Data {
        try JSONEncoder().encode(value) + Data("\n".utf8)
    }

    static func resolve(_ bookmark: Data) -> URL? {
        var stale = false
        return try? URL(resolvingBookmarkData: bookmark, options: .withSecurityScope, bookmarkDataIsStale: &stale)
    }
}
