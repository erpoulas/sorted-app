import Foundation
import Testing
@testable import Sorted

struct SimilarFolderTests {
    private let folder: TemporaryFolder
    init() throws { folder = try TemporaryFolder() }

    private func addMaze(in name: String, main: String = "print('maze')") throws {
        try folder.add("\(name)/main.py", main)
        try folder.add("\(name)/helpers.py", "print('help')")
        try folder.add("\(name)/levels/one.txt", "#####")
    }

    @Test func aCopyWithOneChangedFileIsSimilar() throws {
        try addMaze(in: "maze")
        try addMaze(in: "maze copy", main: "print('better maze')")
        let result = try folder.scan()
        let group = try #require(result.similarFolders.first)
        #expect(result.duplicateFolders.isEmpty)
        #expect(group.files.count == 2)
        let comparison = try #require(group.comparison(for: group.files[1]))
        #expect(comparison.same.count == 2)
        #expect(comparison.changed == ["main.py"])
        #expect(comparison.onlyHere.isEmpty)
    }

    @Test func theNewestFolderComesFirst() throws {
        try addMaze(in: "maze")
        try addMaze(in: "maze copy", main: "print('better maze')")
        let old = [FileAttributeKey.modificationDate: Date(timeIntervalSince1970: 1_700_000_000)]
        for path in ["main.py", "helpers.py", "levels/one.txt"] {
            try FileManager.default.setAttributes(old, ofItemAtPath: folder.url.appending(path: "maze/\(path)").path)
        }
        let group = try #require(try folder.scan().similarFolders.first)
        #expect(group.files.map(\.url.lastPathComponent) == ["maze copy", "maze"])
    }

    @Test func filesYouWouldLoseAreNamed() throws {
        try addMaze(in: "maze")
        try addMaze(in: "archive/maze")
        try folder.add("maze/extra idea.py", "unique work")
        let group = try #require(try folder.scan().similarFolders.first)
        let onlyHere = group.files.compactMap { group.comparison(for: $0) }.flatMap(\.onlyHere)
        let onlyInNewest = try #require(group.comparisons.values.first).onlyInNewest
        #expect(onlyHere + onlyInNewest == ["extra idea.py"])
    }

    @Test func downloadedPackagesAndBuildsDoNotHideACopy() throws {
        try addMaze(in: "maze")
        try addMaze(in: "maze copy")
        try folder.add("maze/node_modules/big/index.js", "library")
        try folder.add("maze copy/build/out.js", "made by a tool")
        let group = try #require(try folder.scan().similarFolders.first)
        #expect(group.comparisons.values.allSatisfy { $0.changed.isEmpty && $0.onlyHere.isEmpty })
    }

    @Test func differentProjectsAreNotSimilar() throws {
        try addMaze(in: "maze")
        try folder.add("weather/main.py", "print('sun')")
        try folder.add("weather/forecast.py", "print('rain')")
        try folder.add("weather/cities.txt", "Lisbon")
        #expect(try folder.scan().similarFolders.isEmpty)
    }

    @Test func exactCopiesAreNotListedTwice() throws {
        try addMaze(in: "maze")
        try addMaze(in: "maze copy")
        let result = try folder.scan()
        #expect(result.duplicateFolders.count == 1 && result.similarFolders.isEmpty)
    }

    @MainActor @Test func similarFoldersAreNeverMarkedTrashForYou() async throws {
        try addMaze(in: "maze")
        try addMaze(in: "maze copy", main: "print('better maze')")
        let model = AppModel()
        model.open(folder.url)
        await model.scan()
        #expect(model.similarFolders.count == 1)
        #expect(model.cleanSelection.isEmpty)
        model.setMarked([model.similarFolders[0].files[1]], true)
        #expect(model.cleanSelection.count == 1)
    }
}
