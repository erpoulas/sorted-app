import Foundation
import Testing
@testable import Sorted

/// Documents may be listed, but only a person can mark one Trash.
@MainActor
struct DocumentSafetyTests {
    private let folder: TemporaryFolder
    private let model = AppModel()
    init() throws { folder = try TemporaryFolder() }

    private func markedNames() async -> Set<String> {
        model.open(folder.url)
        await model.scan()
        return Set(model.cleanSelection.map(\.url.lastPathComponent))
    }

    @Test(arguments: ["docx", "doc", "pages", "pdf", "pptx", "xlsx"])
    func copiesOfDocumentsStartOnKeep(type: String) async throws {
        try folder.add("essay.\(type)", "same")
        try folder.add("essay (1).\(type)", "same")
        #expect(await markedNames().isEmpty)
        #expect(model.duplicates.count == 1)
    }

    @Test func copiesOfOtherFilesAreStillMarked() async throws {
        try folder.add("beach.jpg", "same")
        try folder.add("beach (1).jpg", "same")
        #expect(await markedNames() == ["beach (1).jpg"])
    }

    @Test func aCopiedFolderWithADocumentInsideStartsOnKeep() async throws {
        for name in ["School", "School copy"] {
            try folder.add("\(name)/notes/essay.docx", "same")
            try folder.add("\(name)/beach.jpg", "sand")
        }
        #expect(await markedNames().isEmpty)
        #expect(model.duplicateFolders.count == 1)
    }

    @Test func wordsHiddenLeftoversAreNotShown() async throws {
        try folder.add("~$essay.docx", "owner")
        #expect(await markedNames().isEmpty)
        #expect(model.result?.junk.isEmpty == true && model.result?.files.isEmpty == true)
    }

    @Test func aRealDocumentWithAnOddNameIsNotJunk() async throws {
        try folder.add("~$essay.docx", String(repeating: "words ", count: 1000))
        #expect(await markedNames().isEmpty)
        #expect(model.result?.junk.isEmpty == true && model.result?.files.count == 1)
    }
}
