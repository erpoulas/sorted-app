import Testing
@testable import Sorted

struct FolderPlannerTests {
    @Test func oneFileDoesNotGetItsOwnSubfolder() {
        let tidy = FolderPlanner.withoutTinySubfolders(["bread": "Recipes/Banana Bread", "a": "Photos/Beach", "b": "Photos/Beach"])
        #expect(tidy == ["bread": "Recipes", "a": "Photos/Beach", "b": "Photos/Beach"])
    }
}
