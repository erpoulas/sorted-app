import Foundation
import Testing
@testable import Sorted

/// Changing the plan before anything moves.
@MainActor
struct PlanEditingTests {
    private let sort = SortModel(items: ["a.txt", "b.txt"].map { name in
        let file = FileItem(url: URL(fileURLWithPath: "/mess/\(name)"), size: 1, type: "File", created: nil, modified: nil)
        return SortItem(file: file, profile: nil, destination: "Recipes")
    })

    @Test func aNewFolderIsListedEvenWhileEmpty() {
        sort.addFolder("Baking")
        #expect(sort.folders == ["Baking", "Recipes"])
    }

    @Test func filesCanMoveIntoANewFolder() {
        sort.addFolder("Baking")
        sort.move(["/mess/a.txt"], to: "Baking")
        #expect(sort.items.map(\.destination) == ["Baking", "Recipes"])
    }

    @Test func anEmptyFolderCanBeRenamed() {
        sort.addFolder("Baking")
        sort.rename("Baking", to: "Cakes")
        #expect(sort.folders == ["Cakes", "Recipes"])
    }

    @Test(arguments: ["", "   ", "Recipes", "recipes"])
    func aBlankOrRepeatedNameAddsNothing(name: String) {
        sort.addFolder(name)
        #expect(sort.folders == ["Recipes"])
    }

    @Test func aNewFolderCannotLeadOutsideSorted() {
        sort.addFolder("../../Elsewhere")
        #expect(sort.folders == ["Elsewhere", "Recipes"])
    }

    @Test func startingAgainForgetsNewFolders() {
        sort.addFolder("Baking")
        sort.reset()
        #expect(sort.folders.isEmpty)
    }
}
