import Foundation
import Testing
@testable import Sorted

/// Sorting into folders that were there before.
@MainActor
struct ExistingFolderTests {
    private let folder: TemporaryFolder
    private let model = AppModel()
    init() throws { folder = try TemporaryFolder() }

    private func scan() async {
        model.open(folder.url)
        await model.scan()
    }

    private func existing(_ name: String) -> ExistingFolder {
        ExistingFolder(name: name, url: folder.url.appending(path: name), examples: [])
    }

    private func notes(to destination: String) -> SortItem {
        let file = FileItem(url: folder.url.appending(path: "notes.txt"), size: 5, type: "File", created: nil, modified: nil)
        return SortItem(file: file, profile: nil, destination: destination)
    }

    @Test func aNamedFolderStaysAndTheRestIsSorted() async throws {
        try folder.add("Taxes/w2.txt", "wages")
        try folder.add("New Folder (2)/beach.jpg", "sand")
        try folder.add("notes.txt")
        await scan()
        #expect(model.foldersThatCanStay.map(\.url.lastPathComponent).sorted() == ["New Folder (2)", "Taxes"])
        #expect(Set(model.sortableItems.map(\.url.lastPathComponent)) == ["notes.txt", "New Folder (2)"])
        #expect(model.existingFolders.map(\.name) == ["Taxes"])
    }

    @Test func aFolderCanBeSortedInsteadOfStaying() async throws {
        try folder.add("Taxes/w2.txt", "wages")
        await scan()
        let taxes = try #require(model.foldersThatCanStay.first)
        model.setStays(taxes, false)
        #expect(model.sortableItems == [taxes])
        #expect(model.existingFolders.isEmpty)
    }

    @Test func codeFoldersAreNotPlacesForOtherFiles() async throws {
        try folder.add("maze-game/main.py", "print()")
        await scan()
        #expect(model.foldersThatCanStay.isEmpty)
    }

    @Test func foldersFromTheLastSortAreUsedAgain() async throws {
        try folder.add("Sorted/Recipes/soup.txt", "soup")
        try folder.add("Sorted/Unsorted/what.txt", "what")
        await scan()
        #expect(model.existingFolders.map(\.name) == ["Recipes"])
    }

    @Test(arguments: ["New Folder", "untitled folder 3", "Stuff", "misc", "temp", "Trip copy", "Downloads (1)"])
    func vagueNamesStartUnticked(name: String) { #expect(!ExistingFolder.hasClearName(name)) }

    @Test(arguments: ["Taxes", "2024", "Trip to Lisbon", "Band stuff"])
    func clearNamesStartTicked(name: String) { #expect(ExistingFolder.hasClearName(name)) }

    @Test func filesGoIntoTheFolderThatIsAlreadyThere() {
        let sort = SortModel(items: [notes(to: "Taxes")], existingFolders: [existing("Taxes")])
        #expect(sort.moves(in: folder.url).map(\.to.path) == [folder.url.path + "/Taxes/notes.txt"])
    }

    @Test func newFoldersStillGoInsideSorted() {
        let sort = SortModel(items: [notes(to: "Recipes/Soup")], existingFolders: [existing("Taxes")])
        #expect(sort.moves(in: folder.url).map(\.to.path) == [folder.url.path + "/Sorted/Recipes/Soup/notes.txt"])
    }

    @Test func capitalLettersDoNotMakeASecondFolder() {
        #expect(ExistingFolder.matchingCapitals(of: "taxes/2024", in: [existing("Taxes")]) == "Taxes/2024")
    }
}
