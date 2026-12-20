import Foundation
import Testing
@testable import Sorted

/// The overview at the top of the Clean up step.
@MainActor
struct CleanupSectionTests {
    private let folder: TemporaryFolder
    private let model = AppModel()
    init() throws { folder = try TemporaryFolder() }

    private func scan() async {
        model.open(folder.url)
        await model.scan()
    }

    @Test func onlySectionsWithSomethingInThemAreListed() async throws {
        try folder.add("beach.jpg", "same")
        try folder.add("beach (1).jpg", "same")
        try folder.add("Thumbs.db", "junk")
        await scan()
        #expect(model.filledSections == [.copies, .junk])
    }

    @Test func theCopyThatStaysIsNotCounted() async throws {
        for name in ["beach.jpg", "beach (1).jpg", "beach (2).jpg"] { try folder.add(name, "same") }
        await scan()
        #expect(model.count(in: .copies) == 2)
    }

    @Test func spaceToFreeIsTheExtraCopiesAndJunk() async throws {
        try folder.add("beach.jpg", "12345")
        try folder.add("beach (1).jpg", "12345")
        try folder.add("Thumbs.db", "123")
        try folder.add("notes.txt", "keep me")
        await scan()
        #expect(model.bytesToFree == 8)
    }

    @Test func junkInsideACopiedFolderIsNotCountedTwice() async throws {
        for name in ["Trip", "Trip copy"] {
            try folder.add("\(name)/beach.jpg", "12345")
            try folder.add("\(name)/Thumbs.db", "123")
        }
        await scan()
        let extra = try #require(DuplicateFolderFinder.extraCopies(in: model.duplicateFolders).first)
        #expect(model.bytesToFree == extra.size + 3)  // the copy, and the junk in the folder that stays
    }

    @Test func aTidyFolderHasNothingToFree() async throws {
        try folder.add("notes.txt")
        await scan()
        #expect(model.filledSections.isEmpty)
        #expect(model.bytesToFree == 0)
    }
}
