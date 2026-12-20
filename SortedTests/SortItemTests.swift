import Foundation
import Testing
@testable import Sorted

struct SortItemTests {
    private func item(_ name: String, suggesting suggestion: String, isFolder: Bool = false) -> SortItem {
        let file = FileItem(
            url: URL(fileURLWithPath: "/mess/\(name)"), size: 1, type: "File", created: nil, modified: nil, isFolder: isFolder)
        let profile = FileProfile(
            summary: "", category: "", subcategory: nil, suggestedName: suggestion, detectedDate: nil, isClear: true, confidence: 1)
        return SortItem(file: file, profile: profile, destination: "School")
    }

    @Test func nothingIsRenamedUntilYouSaySo() {
        #expect(item("scan0021.pdf", suggesting: "Mitosis Notes").finalName == "scan0021.pdf")
    }

    @Test(arguments: ["Mitosis Notes", "Mitosis Notes.pdf", "Mitosis Notes.PDF"])
    func aNewNameKeepsTheExtension(suggestion: String) {
        var scan = item("scan0021.pdf", suggesting: suggestion)
        scan.usesNewName = true
        #expect(scan.finalName == "Mitosis Notes.pdf")
    }

    @Test func aNewNameCannotLeadToAnotherFolder() {
        var scan = item("scan0021.pdf", suggesting: "Mitosis")
        scan.newName = "../../elsewhere"
        scan.usesNewName = true
        #expect(!scan.finalName.contains("/"))
    }

    @Test func anEmptyNameKeepsTheOldOne() {
        var scan = item("scan0021.pdf", suggesting: "Mitosis")
        scan.newName = " "
        scan.usesNewName = true
        #expect(scan.finalName == "scan0021.pdf")
    }

    @Test func nearlyTheSameNameIsNotWorthSuggesting() {
        #expect(item("boarding-pass.pdf", suggesting: "Boarding Pass").suggestedName == nil)
    }

    @Test func foldersCanGetBetterNamesToo() {
        var folder = item("New Folder (2)", suggesting: "Camping Photos", isFolder: true)
        folder.usesNewName = true
        #expect(folder.finalName == "Camping Photos")
    }

    @Test func codeIsNeverRenamed() {
        var file = item("hw4.py", suggesting: "Vowel Counter").file
        file.hasCode = true
        let profile = FileProfile(
            summary: "", category: "", subcategory: nil, suggestedName: "Vowel Counter", detectedDate: nil, isClear: true, confidence: 1)
        #expect(SortItem(file: file, profile: profile, destination: "School").suggestedName == nil)
    }
}
