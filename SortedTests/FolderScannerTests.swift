import Foundation
import Testing
@testable import Sorted

struct FolderScannerTests {
    private let folder: TemporaryFolder
    init() throws { folder = try TemporaryFolder() }

    private func names(_ files: [FileItem]) -> Set<String> { Set(files.map(\.url.lastPathComponent)) }

    @Test func leftoverWindowsFilesAreJunk() throws {
        for name in ["Thumbs.db", "desktop.ini", "setup.exe", "notes.txt"] { try folder.add(name) }
        let result = try folder.scan()
        #expect(names(result.junk) == ["Thumbs.db", "desktop.ini", "setup.exe"])
        #expect(names(result.files) == ["notes.txt"])
    }

    @Test func theCopyWithTheRealNameIsKept() throws {
        try folder.add("essay.txt", "same words")
        try folder.add("essay (1).txt", "same words")
        try folder.add("other.txt", "diff words")
        let groups = try folder.scan().duplicates
        #expect(groups.count == 1)
        #expect(groups[0].keeper.hasSuffix("/essay.txt"))
        #expect(groups[0].keeperReason == "Has the original name")
    }

    @Test func aCameraNameStillCountsAsTheOriginal() throws {
        try folder.add("IMG_2093.jpg", "beach")
        try folder.add("IMG_2093 (1).jpg", "beach")
        let group = try #require(try folder.scan().duplicates.first)
        #expect(group.keeper.hasSuffix("/IMG_2093.jpg"))
        #expect(group.keeperReason == "Has the original name")
    }

    @Test func aFiledCopyBeatsOneInDownloads() throws {
        try folder.add("Downloads/essay.txt", "same words")
        try folder.add("School/essay.txt", "same words")
        let group = try #require(try folder.scan().duplicates.first)
        #expect(group.keeper.hasSuffix("/School/essay.txt"))
        #expect(group.keeperReason == "Already filed outside Downloads")
    }

    @Test func codeProjectsAreLeftAlone() throws {
        try folder.add("website/.git/config")
        try folder.add("website/page.html")
        let result = try folder.scan()
        #expect(result.files.isEmpty && result.folders.isEmpty)
        #expect(names(result.codeFolders) == ["website"])
    }

    @Test(arguments: ["scene.blend", "scene.blend1", "movie.prproj", "intro.aep", "poster.indd"])
    func foldersWithLinkedProjectsNeverMove(project: String) throws {
        try folder.add("film/\(project)")
        try folder.add("photos/beach.jpg")
        #expect(names(try folder.scan().folders) == ["photos"])
    }
}
