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
        let onlyInFirst = try #require(group.comparisons.values.first).onlyInFirst
        #expect(onlyHere + onlyInFirst == ["extra idea.py"])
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

/// Folders of schoolwork and other files, not only code.
struct SimilarSchoolFolderTests {
    private let folder: TemporaryFolder
    init() throws { folder = try TemporaryFolder() }

    private func addHomework(in name: String, notebook: String = "Homework 1.ipynb", answer: String) throws {
        try folder.add("\(name)/\(notebook)", answer)
        try folder.add("\(name)/tree.png", "a picture of a tree")
        try folder.add("\(name)/graph.png", "a picture of a graph")
    }

    private func similar() throws -> [Set<String>] {
        try folder.scan().similarFolders.map { Set($0.files.map { String($0.id.dropFirst(folder.url.path.count + 1)) }) }
    }

    @Test func homeworkDeepInsideASchoolFolderIsCompared() throws {
        try addHomework(in: "School/AI/hw1", answer: "my answers")
        try addHomework(in: "School/AI/HW 1/HW 1", answer: "blank")
        try folder.add("School/AI/slides.pdf", "slides")
        #expect(try similar() == [["School/AI/hw1", "School/AI/HW 1"]])
    }

    @Test func exactCopiesInDifferentPlacesAreFound() throws {
        try addHomework(in: "School/hw1", answer: "my answers")
        try addHomework(in: "School/AI/hw1", answer: "my answers")
        try folder.add("School/AI/slides.pdf", "slides")
        let result = try folder.scan()
        #expect(result.duplicateFolders.map(\.files.count) == [2])
        #expect(result.similarFolders.isEmpty && result.duplicates.isEmpty)
    }

    @Test func aRenamedNotebookCountsAsChanged() throws {
        for (name, notebook) in [("HW 6", "Homework_6_Lastname.ipynb"), ("Homework_6_Lee", "Homework_6_Lee.ipynb")] {
            try folder.add("AI/\(name)/\(notebook)", "answers in \(name)")
            try folder.add("AI/\(name)/results.png", "a picture")
        }
        #expect(try similar() == [["AI/HW 6", "AI/Homework_6_Lee"]])
    }

    @Test func aFolderIsNotSimilarToABiggerOneThatHoldsItsCopy() throws {
        try addHomework(in: "hw1", answer: "my answers")
        try addHomework(in: "AI/HW 1", answer: "blank")
        for number in 1...6 { try folder.add("AI/lecture \(number).pdf", "lecture \(number)") }
        #expect(try similar() == [["hw1", "AI/HW 1"]])
    }

    @Test func onlyTheBiggestSimilarFoldersAreListed() throws {
        for copy in ["School", "Backup"] {
            try addHomework(in: "\(copy)/hw1", answer: "answers in \(copy)")
            for number in 1...4 { try folder.add("\(copy)/notes \(number).pdf", "notes \(number)") }
        }
        #expect(try similar() == [["School", "Backup"]])
    }

    @Test func filesInSimilarFoldersAreNotListedOneByOne() throws {
        try addHomework(in: "AI/hw1", answer: "my answers")
        try addHomework(in: "AI/HW 1", answer: "blank")
        #expect(try folder.scan().duplicates.isEmpty)
    }

    @Test func codeInsideASchoolFolderIsPartOfTheComparison() throws {
        try addHomework(in: "AI/hw1", answer: "my answers")
        try addHomework(in: "AI/HW 1", answer: "my answers")
        try folder.add("AI/HW 1/code/main.py", "unique work")
        let group = try #require(try folder.scan().similarFolders.first)
        let comparison = try #require(group.comparisons.values.first)
        #expect(comparison.onlyHere + comparison.onlyInFirst == ["code/main.py"])
    }
}
