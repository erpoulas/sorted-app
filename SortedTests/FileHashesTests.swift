import Foundation
import Testing
@testable import Sorted

/// Each file is read from the disk once per scan, however many steps need its fingerprint.
struct FileHashesTests {
    private let folder: TemporaryFolder
    init() throws { folder = try TemporaryFolder() }

    /// Reads files like the real thing, but counts how often each one is read.
    private final class CountingReader {
        var reads: [String: Int] = [:]
        func read(_ url: URL) throws -> String {
            reads[url.path, default: 0] += 1
            return try DuplicateFinder.sha256(of: url)
        }
    }

    @Test func askingTwiceReadsTheFileOnce() throws {
        try folder.add("essay.txt", "words")
        let reader = CountingReader()
        let hashes = FileHashes(read: reader.read)
        let file = folder.url.appending(path: "essay.txt")
        let first = try hashes.hash(of: file)
        #expect(try hashes.hash(of: file) == first)
        #expect(reader.reads[file.path] == 1)
    }

    @Test func sameContentsGiveTheSameFingerprint() throws {
        try folder.add("a.txt", "same")
        try folder.add("b.txt", "same")
        try folder.add("c.txt", "different")
        let hashes = FileHashes()
        let (a, b, c) = try (
            hashes.hash(of: folder.url.appending(path: "a.txt")),
            hashes.hash(of: folder.url.appending(path: "b.txt")),
            hashes.hash(of: folder.url.appending(path: "c.txt")))
        #expect(a == b)
        #expect(a != c)
    }

    /// Copied folders, similar folders and copied files all need fingerprints, often of the same files.
    @Test func aScanReadsEachFileOnce() throws {
        // Two copies of a folder, two versions of a project, and a file copied on its own.
        try folder.add("Backup/notes.txt", "notes")
        try folder.add("Backup/plan.txt", "plan")
        try folder.add("Backup copy/notes.txt", "notes")
        try folder.add("Backup copy/plan.txt", "plan")
        try folder.add("maze/main.py", "print('maze')")
        try folder.add("maze/helpers.py", "print('help')")
        try folder.add("maze/levels/one.txt", "#####")
        try folder.add("maze copy/main.py", "print('better')")
        try folder.add("maze copy/helpers.py", "print('help')")
        try folder.add("maze copy/levels/one.txt", "#####")
        try folder.add("photo.jpg", "pixels")
        try folder.add("photo (1).jpg", "pixels")

        let reader = CountingReader()
        let result = try folder.scan(hashes: FileHashes(read: reader.read))

        // The scan still finds everything.
        #expect(!result.duplicateFolders.isEmpty)
        #expect(!result.similarFolders.isEmpty)
        #expect(result.duplicates.contains { $0.files.contains { $0.url.lastPathComponent == "photo (1).jpg" } })
        // Every step asked for fingerprints, and no file was read twice.
        #expect(reader.reads.keys.contains { $0.hasSuffix("/Backup/notes.txt") })
        #expect(reader.reads.keys.contains { $0.hasSuffix("/maze/helpers.py") })
        #expect(reader.reads.keys.contains { $0.hasSuffix("/photo.jpg") })
        #expect(reader.reads.values.allSatisfy { $0 == 1 }, "\(reader.reads.filter { $0.value > 1 })")
    }
}
