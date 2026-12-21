import Foundation
@testable import Sorted

/// A folder of pretend files that deletes itself when the test is over.
final class TemporaryFolder {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory.appending(path: "SortedTests-\(UUID().uuidString)").resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: url) }

    func add(_ path: String, _ contents: String = "hello") throws {
        let file = url.appending(path: path)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(contents.utf8).write(to: file)
    }

    func contains(_ path: String) -> Bool { FileManager.default.fileExists(atPath: url.appending(path: path).path) }

    func scan(apps: [String] = [], hashes: FileHashes = FileHashes()) throws -> ScanResult {
        try FolderScanner.scan(root: url, installedApps: apps, hashes: hashes) { _ in }
    }
}
