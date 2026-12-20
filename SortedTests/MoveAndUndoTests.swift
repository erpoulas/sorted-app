import Foundation
import Testing
@testable import Sorted

/// One at a time, because they share the undo history.
@Suite(.serialized)
struct MoveAndUndoTests {
    private let folder: TemporaryFolder
    init() throws { folder = try TemporaryFolder() }

    private func move(_ name: String, to destination: String) throws -> Outcome {
        let item = try #require(try folder.scan().files.first { $0.url.lastPathComponent == name })
        return try FileMover.move([(item, folder.url.appending(path: destination))], root: folder.url)
    }

    @Test func undoPutsAFileBackAndRemovesTheEmptyFolders() throws {
        try folder.add("notes.txt")
        #expect(try move("notes.txt", to: "Sorted/School/notes.txt").problems.isEmpty)
        #expect(folder.contains("Sorted/School/notes.txt"))

        _ = try FileRestorer.undoLast()
        #expect(folder.contains("notes.txt"))
        #expect(!folder.contains("Sorted"))
    }

    @Test func nothingIsEverOverwritten() throws {
        try folder.add("notes.txt", "new")
        try folder.add("Sorted/notes.txt", "older file")
        let item = try #require(try folder.scan().files.first { $0.id == folder.url.appending(path: "notes.txt").path })
        _ = try FileMover.move([(item, folder.url.appending(path: "Sorted/notes.txt"))], root: folder.url)
        #expect(folder.contains("Sorted/notes.txt"))
        #expect(folder.contains("Sorted/notes 2.txt"))
        _ = try FileRestorer.undoLast()
    }

    @Test func aFileCannotBeMovedOutsideTheChosenFolder() throws {
        try folder.add("notes.txt")
        #expect(try move("notes.txt", to: "../escaped.txt").done.isEmpty)
        #expect(folder.contains("notes.txt"))
    }

    @Test func aFileThatChangedSinceTheScanIsLeftAlone() throws {
        try folder.add("notes.txt", "before")
        let item = try #require(try folder.scan().files.first)
        try folder.add("notes.txt", "changed since the scan")
        let outcome = try FileMover.move([(item, folder.url.appending(path: "Sorted/notes.txt"))], root: folder.url)
        #expect(outcome.done.isEmpty && outcome.problems.count == 1)
    }
}
