import Foundation
import Testing
@testable import Sorted

struct FolderPathTests {
    private let root = URL(fileURLWithPath: "/Users/jordan/Downloads")

    @Test func everyFolderOnTheWayToAFileCanBeOpened() {
        let file = root.appending(path: "School/Fall 2026/essay.docx")
        #expect(FolderPath.folders(to: file, root: root).map(\.path) == [
            "/Users/jordan/Downloads", "/Users/jordan/Downloads/School", "/Users/jordan/Downloads/School/Fall 2026",
        ])
    }

    @Test func aLooseFileIsOnlyInTheChosenFolder() {
        #expect(FolderPath.folders(to: root.appending(path: "essay.docx"), root: root).map(\.path) == [root.path])
    }
}
