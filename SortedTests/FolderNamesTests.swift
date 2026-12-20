import Testing
@testable import Sorted

struct FolderNamesTests {
    @Test func aFolderPathNeverLeadsOutsideTheSortedFolder() {
        #expect(FolderNames.cleanPath(["..", "../../Secrets"]) == "Secrets")
        #expect(FolderNames.cleanPath(["/etc", nil]) == "etc")
    }

    @Test func aFolderPathHasAtMostTwoLevels() {
        #expect(FolderNames.cleanPath(["School", "Biology", "Labs"]) == "School/Biology")
    }

    @Test func emptyAnswersGoToUnsorted() {
        #expect(FolderNames.cleanPath([nil, "none", " "]) == FolderNames.unsorted)
    }

    @Test func aNotApplicableAnswerIsNotAFolder() {
        #expect(FolderNames.cleanPath(["Personal", "N/A"]) == "Personal")
    }

    @Test func aFolderIsNotRepeatedInsideItself() {
        #expect(FolderNames.cleanPath(["Photos", "photos"]) == "Photos")
    }
}
