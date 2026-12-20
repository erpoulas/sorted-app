import Foundation
import Testing
@testable import Sorted

struct CodeFolderTests {
    private let folder: TemporaryFolder
    init() throws { folder = try TemporaryFolder() }

    private func addMaze(in name: String, level: String = "#####") throws {
        try folder.add("\(name)/main.py", "print('maze')")
        try folder.add("\(name)/helpers.py", "print('help')")
        try folder.add("\(name)/levels/one.txt", level)
    }

    @Test func matchingFilesInsideCodeFoldersAreNeverListed() throws {
        try folder.add("maze/main.py", "same")
        try folder.add("maze/backup.py", "same")
        let result = try folder.scan()
        #expect(result.duplicates.isEmpty && result.files.isEmpty)
        #expect(result.codeFolders.count == 1)
    }

    @Test func aCodeFolderCopiedExactlyIsFound() throws {
        try addMaze(in: "maze")
        try addMaze(in: "maze copy")
        let group = try #require(try folder.scan().duplicateFolders.first)
        #expect(group.keeper.hasSuffix("/maze"))
        #expect(group.files.count == 2)
    }

    @Test func oneDifferentFileMeansItIsNotACopy() throws {
        try addMaze(in: "maze", level: "#####")
        try addMaze(in: "maze copy", level: "##.##")
        #expect(try folder.scan().duplicateFolders.isEmpty)
    }

    @Test func aDifferentHiddenHistoryMeansItIsNotACopy() throws {
        try addMaze(in: "maze")
        try addMaze(in: "maze copy")
        try folder.add("maze/.git/HEAD", "one")
        try folder.add("maze copy/.git/HEAD", "two")
        #expect(try folder.scan().duplicateFolders.isEmpty)
    }

    @Test func filesInACopiedFolderAreNotListedOneByOne() throws {
        try folder.add("photos/beach.txt", "sand")
        try folder.add("photos copy/beach.txt", "sand")
        let result = try folder.scan()
        #expect(result.duplicateFolders.count == 1)
        #expect(result.duplicates.isEmpty)
    }

    @Test func aCopyThatChangedSinceTheScanIsLeftAlone() throws {
        try addMaze(in: "maze")
        try addMaze(in: "maze copy")
        let group = try #require(try folder.scan().duplicateFolders.first)
        try folder.add("maze copy/new idea.py", "unsaved work")
        let outcome = try FileMover.trash([group.files[1]], keepers: [group.files[1].id: group.files[0]], root: folder.url)
        #expect(outcome.done.isEmpty)
        #expect(folder.contains("maze copy/new idea.py"))
    }
}
