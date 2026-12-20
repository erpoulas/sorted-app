import Testing
@testable import Sorted

struct FolderTreeTests {
    private func drawing(_ paths: [String]) -> [String] {
        FolderTree.rows(for: paths).map { String(repeating: "  ", count: $0.depth) + $0.name }
    }

    @Test func filesAreShownInsideTheirFolders() {
        #expect(drawing(["Downloads/essay.txt", "Downloads/School/essay.txt"]) == [
            "Downloads", "  essay.txt", "  School", "    essay.txt",
        ])
    }

    @Test func foldersWithNothingElseInThemShareOneLine() {
        #expect(drawing(["Downloads/School/Fall/essay.txt"]) == ["Downloads › School › Fall", "  essay.txt"])
    }

    @Test func onlyFilesKnowTheirFullPath() {
        #expect(FolderTree.rows(for: ["Downloads/essay.txt"]).map(\.file) == [nil, "Downloads/essay.txt"])
    }
}
