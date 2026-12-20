import Foundation
import Testing
@testable import Sorted

struct VersionFinderTests {
    private let folder: TemporaryFolder
    init() throws { folder = try TemporaryFolder() }

    /// Adds files with different contents, oldest first.
    private func addOldestFirst(_ names: [String]) throws {
        for (index, name) in names.enumerated() {
            try folder.add(name, "draft number \(index)")
            let date = Date(timeIntervalSince1970: Double(1_700_000_000 + index * 86_400))
            try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: folder.url.appending(path: name).path)
        }
    }

    private func versions() throws -> [[String]] {
        try folder.scan().versions.map { $0.files.map(\.url.lastPathComponent) }
    }

    @Test func draftsAreGroupedWithTheNewestFirst() throws {
        try addOldestFirst(["essay_v1.docx", "essay_v2.docx", "essay_FINAL.docx", "essay FINAL final (1).docx"])
        #expect(try versions() == [["essay FINAL final (1).docx", "essay_FINAL.docx", "essay_v2.docx", "essay_v1.docx"]])
    }

    @Test(arguments: [
        ["hw1.pdf", "hw2.pdf"], ["chapter 1.pdf", "chapter 2.pdf"], ["download (1).pdf", "download (2).pdf"],
        ["IMG_1.jpg", "IMG_1 (1).jpg"], ["essay_v1.docx", "essay_v2.pdf"], ["main_v1.py", "main_v2.py"],
        ["one/essay_v1.docx", "two/essay_v2.docx"],
    ])
    func differentFilesAreNotVersions(names: [String]) throws {
        try addOldestFirst(names)
        #expect(try versions().isEmpty)
    }

    @Test func exactCopiesAreLeftToTheCopiesList() throws {
        try folder.add("essay.docx", "same")
        try folder.add("essay (1).docx", "same")
        let result = try folder.scan()
        #expect(result.versions.isEmpty && result.duplicates.count == 1)
    }

    @MainActor @Test func oldVersionsAreNeverMarkedTrashForYou() async throws {
        try addOldestFirst(["essay_v1.docx", "essay_v2.docx"])
        let model = AppModel()
        model.open(folder.url)
        await model.scan()
        #expect(model.versions.count == 1)
        #expect(model.cleanSelection.isEmpty)
    }
}
