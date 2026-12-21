import Foundation
import Testing
@testable import Sorted

/// Comparing folders can take a while on a big disk, so the progress bar has to keep moving.
struct FolderProgressTests {
    private let folder: TemporaryFolder
    init() throws { folder = try TemporaryFolder() }

    /// Keeps every progress update. The scan may send them from another thread, hence the lock.
    private final class Recorder: @unchecked Sendable {
        private let lock = NSLock()
        private var updates: [ScanProgress] = []
        func record(_ progress: ScanProgress) { lock.withLock { updates.append(progress) } }
        func labels(startingWith start: String) -> [ScanProgress] { lock.withLock { updates.filter { $0.label.hasPrefix(start) } } }
    }

    private func scanWithProgress() throws -> Recorder {
        // Two copies of a folder, and two versions of a project.
        try folder.add("Backup/notes.txt", "notes")
        try folder.add("Backup/plan.txt", "plan")
        try folder.add("Backup copy/notes.txt", "notes")
        try folder.add("Backup copy/plan.txt", "plan")
        try folder.add("maze/main.py", "print('maze')")
        try folder.add("maze/helpers.py", "print('help')")
        try folder.add("maze copy/main.py", "print('better')")
        try folder.add("maze copy/helpers.py", "print('help')")
        let recorder = Recorder()
        _ = try FolderScanner.scan(root: folder.url, installedApps: [], progress: recorder.record)
        return recorder
    }

    @Test func comparingFoldersCountsUp() throws {
        let updates = try scanWithProgress().labels(startingWith: "Comparing folders, ")
        let total = try #require(updates.last?.label.split(separator: " ").last)
        #expect(updates.first?.label == "Comparing folders, 1 of \(total)")
        #expect(updates.last?.label == "Comparing folders, \(total) of \(total)")
        #expect(updates.allSatisfy { ($0.fraction ?? -1) >= 0 && ($0.fraction ?? 2) <= 1 })
    }

    @Test func readingFoldersCountsUp() throws {
        let updates = try scanWithProgress().labels(startingWith: "Reading folders, ")
        #expect(updates.first?.label.hasPrefix("Reading folders, 1 of ") == true)
        #expect(updates.allSatisfy { $0.fraction != nil })
    }

    @Test func lookingForCopiedFoldersCountsUp() throws {
        let updates = try scanWithProgress().labels(startingWith: "Looking for copied folders, ")
        #expect(updates.first?.label.hasPrefix("Looking for copied folders, 1 of ") == true)
        #expect(updates.allSatisfy { $0.fraction != nil })
    }
}
