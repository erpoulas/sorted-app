import Foundation
import Testing
@testable import Sorted

/// The buttons that mark a whole section at once.
@MainActor
struct WholeSectionTests {
    private let folder: TemporaryFolder
    private let model = AppModel()
    init() throws { folder = try TemporaryFolder() }

    private func scan() async {
        model.open(folder.url)
        await model.scan()
    }

    private var markedNames: Set<String> { Set(model.cleanSelection.map(\.url.lastPathComponent)) }

    @Test func keepAllUnmarksOnlyThatSection() async throws {
        try folder.add("beach.jpg", "same")
        try folder.add("beach (1).jpg", "same")
        try folder.add("Thumbs.db", "junk")
        await scan()
        model.keepAll(in: .copies)
        #expect(markedNames == ["Thumbs.db"])
    }

    @Test func trashingTheExtrasReachesIntoSubfolders() async throws {
        try folder.add("beach.jpg", "same")
        try folder.add("Trip/Day one/beach (1).jpg", "same")
        await scan()
        #expect(markedNames.isEmpty)
        model.trashExtras(in: .copies)
        #expect(markedNames == ["beach (1).jpg"])
    }

    @Test func oneCopyAlwaysStays() async throws {
        for name in ["beach.jpg", "beach (1).jpg", "beach (2).jpg"] { try folder.add(name, "same") }
        await scan()
        model.setMarked(model.duplicates.flatMap(\.files), true)
        model.trashExtras(in: .copies)
        #expect(markedNames == ["beach (1).jpg", "beach (2).jpg"])
    }

    @Test func documentsAreStillUpToThePerson() async throws {
        try folder.add("essay.docx", "same")
        try folder.add("essay (1).docx", "same")
        await scan()
        #expect(!model.canTrashExtras(in: .copies))
        model.trashExtras(in: .copies)
        #expect(markedNames.isEmpty)
    }

    @Test func aChoiceToTrashADocumentIsNotUndone() async throws {
        try folder.add("essay.docx", "same")
        try folder.add("essay (1).docx", "same")
        try folder.add("beach.jpg", "sand")
        try folder.add("beach (1).jpg", "sand")
        await scan()
        let essay = try #require(model.duplicates.flatMap(\.files).first { $0.url.lastPathComponent == "essay (1).docx" })
        model.setMarked([essay], true)
        model.trashExtras(in: .copies)
        #expect(markedNames == ["essay (1).docx", "beach (1).jpg"])
    }

    @Test func onlyExactCopiesHaveExtras() async throws {
        try folder.add("Thumbs.db", "junk")
        await scan()
        #expect(!model.canTrashExtras(in: .junk))
    }
}
