import Foundation
import Testing
@testable import Sorted

/// The ways to start besides the Choose button: practising, and dragging a folder in.
@MainActor
struct ChoosingAFolderTests {
    private let folder: TemporaryFolder
    // Its own settings, so a test never changes which folder the real app remembers.
    private let model = AppModel(settings: UserDefaults(suiteName: "SortedTests")!)
    init() throws { folder = try TemporaryFolder() }

    @Test func practiceFilesComeWithTheApp() throws {
        let practice = try PracticeFolder.makeFresh()
        defer { try? FileManager.default.removeItem(at: practice.deletingLastPathComponent()) }
        let names = try FileManager.default.contentsOfDirectory(atPath: practice.path)
        #expect(names.contains("maze-game copy") && names.contains("Thumbs.db"))
    }

    @Test func everyPracticeStartsWithAllTheFiles() throws {
        let first = try PracticeFolder.makeFresh()
        let second = try PracticeFolder.makeFresh()
        defer { for practice in [first, second] { try? FileManager.default.removeItem(at: practice.deletingLastPathComponent()) } }
        #expect(first != second)
    }

    @Test func practisingHasSomethingToCleanUp() async throws {
        await model.practice()
        defer { if let used = model.folder { try? FileManager.default.removeItem(at: used.deletingLastPathComponent()) } }
        #expect(model.step == .cleanUp)
        #expect(model.isPractising)
        #expect(model.filledSections.contains(.copiedFolders) && model.filledSections.contains(.copies))
    }

    @Test func aDroppedFolderIsOpened() {
        #expect(model.openDropped([folder.url]))
        #expect(model.folder?.path == folder.url.path)
        #expect(!model.isPractising)
    }

    @Test func aDroppedFileIsNot() throws {
        try folder.add("notes.txt")
        #expect(!model.openDropped([folder.url.appending(path: "notes.txt")]))
    }

    @Test func severalFoldersAtOnceAreNot() throws {
        try folder.add("One/a.txt")
        try folder.add("Two/b.txt")
        #expect(!model.openDropped(["One", "Two"].map { folder.url.appending(path: $0) }))
    }
}
