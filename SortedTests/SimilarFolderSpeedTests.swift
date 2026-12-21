import Foundation
import Testing
@testable import Sorted

/// Finding similar folders must stay quick when lots of folders share one small file.
struct SimilarFolderSpeedTests {
    private let folder: TemporaryFolder
    init() throws { folder = try TemporaryFolder() }

    /// A big archive and many small projects all hold the same template, so every project shares a file with the
    /// archive. The archive has far too many files to be like any of them, and finding that out should be quick.
    @Test func aBigFolderSharingOneFileIsQuicklyRuledOut() throws {
        let archive = folder.url.appending(path: "Archive")
        try folder.add("Archive/template.txt", "same")
        // Files with a size nothing else has can't match anything, so they are never read and needn't exist.
        let archiveFiles = [entry(archive.appending(path: "template.txt"), size: 4, daysAgo: 0)]
            + (0..<20_000).map { entry(archive.appending(path: "photo \($0).jpg"), size: 10_000 + Int64($0), daysAgo: 1) }

        let projects = try (0..<300).map { number in
            let name = "Project \(number)"
            try folder.add("\(name)/template.txt", "same")
            let url = folder.url.appending(path: name)
            return projectFiles(url, [
                entry(url.appending(path: "template.txt"), size: 4, daysAgo: 2),
                entry(url.appending(path: "main.py"), size: 50_000 + Int64(number), daysAgo: 2),
            ])
        }
        let folders = [projectFiles(archive, archiveFiles)] + projects

        let clock = ContinuousClock()
        var groups: [SimilarFolderGroup] = []
        let time = try clock.measure { groups = try SimilarFolderFinder.find(among: folders, hashes: FileHashes()) { _ in } }

        #expect(!groups.contains { $0.files.contains { $0.url == archive } })
        #expect(time < .seconds(1))
    }

    // MARK: Helpers

    private func entry(_ url: URL, size: Int64, daysAgo: Double) -> ProjectFiles.Entry {
        ProjectFiles.Entry(url: url, size: size, modified: Date.now.addingTimeInterval(-daysAgo * 86_400))
    }

    private func projectFiles(_ url: URL, _ files: [ProjectFiles.Entry]) -> ProjectFiles {
        ProjectFiles(
            folder: FileItem(
                url: url, size: files.compactMap(\.size).reduce(0, +), type: "Folder",
                created: nil, modified: files.compactMap(\.modified).max(), isFolder: true),
            files: files)
    }
}
