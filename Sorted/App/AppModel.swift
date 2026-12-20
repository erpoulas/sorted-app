import AppKit
import Observation

@MainActor @Observable
final class AppModel {
    private(set) var folder: URL?
    private(set) var progress: ScanProgress?  // non-nil while busy
    private(set) var result: ScanResult? { didSet { if result == nil { sort.reset() } } }
    let sort = SortModel()
    private(set) var canUndo = FileRestorer.canUndo
    var marked: Set<FileItem.ID> = []
    var bigFileMB = 100
    var message: String?

    private var scanTask: Task<ScanResult, Error>?
    private static let bookmarkKey = "folderBookmark"

    var isBusy: Bool { progress != nil }
    var isScanning: Bool { scanTask != nil }

    init() { restoreFolder() }

    // MARK: Folder

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "Choose"
        panel.message = "Choose the folder to clean up"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let bookmark = try url.bookmarkData(options: .withSecurityScope)
            UserDefaults.standard.set(bookmark, forKey: Self.bookmarkKey)
        } catch {
            message = "Sorted can use this folder now, but won't remember it: \(error.localizedDescription)"
        }
        open(url)
    }

    private func restoreFolder() {
        guard let bookmark = UserDefaults.standard.data(forKey: Self.bookmarkKey) else { return }
        var stale = false
        guard let url = try? URL(
            resolvingBookmarkData: bookmark, options: .withSecurityScope, bookmarkDataIsStale: &stale)
        else { return }
        open(url)
        if stale, let fresh = try? url.bookmarkData(options: .withSecurityScope) {
            UserDefaults.standard.set(fresh, forKey: Self.bookmarkKey)
        }
    }

    private func open(_ url: URL) {
        folder?.stopAccessingSecurityScopedResource()
        _ = url.startAccessingSecurityScopedResource()
        folder = url
        result = nil
        marked = []
    }

    // MARK: Scan

    func scan() async {
        guard let folder, !isBusy else { return }
        progress = ScanProgress(label: "Starting…")
        result = nil
        marked = []

        let (updates, continuation) = AsyncStream.makeStream(
            of: ScanProgress.self, bufferingPolicy: .bufferingNewest(1))
        let task = Task.detached {
            defer { continuation.finish() }
            return try FolderScanner.scan(root: folder) { continuation.yield($0) }
        }
        scanTask = task
        for await update in updates {
            progress = update
            try? await Task.sleep(for: .milliseconds(50))  // don't redraw for every single file
        }
        do {
            let found = try await task.value
            marked = Set(found.junk.map(\.id))
            for group in found.duplicates where !group.files[0].linksToNearbyFiles {
                marked.formUnion(group.files.filter { $0.id != group.keeper && isLoose($0, in: folder) }.map(\.id))
            }
            result = found
        } catch is CancellationError {
        } catch {
            message = error.localizedDescription
        }
        scanTask = nil
        progress = nil
    }

    /// Not tucked into a subfolder. A subfolder may need its own copy of a file, so those are never pre-ticked.
    func isLoose(_ file: FileItem, in folder: URL) -> Bool {
        let parent = file.url.deletingLastPathComponent().path
        return MovableFolders.looseLocations(root: folder).contains { $0.path == parent }
    }

    func cancelScan() { scanTask?.cancel() }

    // MARK: Sort

    /// Loose files, plus folders that can move as one piece. Linked projects never move.
    var sortableItems: [FileItem] { sortableFiles + (result?.folders ?? []) }

    private var sortableFiles: [FileItem] {
        guard let folder else { return [] }
        return (result?.files ?? []).filter { isLoose($0, in: folder) && !$0.linksToNearbyFiles }
    }

    func applySort() async {
        guard let folder, !isBusy else { return }
        let moves = sort.moves(into: folder.appending(path: "Sorted"))
        progress = ScanProgress(label: "Moving \(moves.count.formatted()) items…")
        do {
            let outcome = try await Task.detached { try FileMover.move(moves, root: folder) }.value
            sort.remove(outcome.done)
            removeFromResult(outcome.done)
            message = report("Moved \(outcome.done.count.formatted()) items into the Sorted folder.", outcome.problems)
        } catch {
            message = "Nothing was changed. \(error.localizedDescription)"
        }
        canUndo = FileRestorer.canUndo
        progress = nil
    }

    // MARK: Review

    var duplicates: [DuplicateGroup] { result?.duplicates ?? [] }

    var bigFiles: [FileItem] {
        let threshold = Int64(max(1, bigFileMB)) * 1_000_000
        return Array((result?.files ?? []).prefix { $0.size >= threshold })  // already largest first
    }

    /// Pictures stay put by default when a linked project might be using them.
    var hasLinkedProjects: Bool { (result?.files ?? []).contains(where: \.linksToNearbyFiles) }

    /// Ticked items that the Clean tab shows. Apply never trashes anything that isn't listed there.
    var cleanSelection: [FileItem] { selected(duplicates.flatMap(\.files) + (result?.junk ?? []) + bigFiles) }

    private func selected(_ items: [FileItem]) -> [FileItem] {
        var seen: Set<FileItem.ID> = []
        return items.filter { marked.contains($0.id) && seen.insert($0.id).inserted }
    }

    func setMarked(_ items: [FileItem], _ on: Bool) {
        if on { marked.formUnion(items.map(\.id)) } else { marked.subtract(items.map(\.id)) }
    }

    /// The new keeper and the old one swap checkbox states.
    func keep(_ file: FileItem, in group: DuplicateGroup) {
        guard let index = result?.duplicates.firstIndex(where: { $0.id == group.id }) else { return }
        if marked.remove(file.id) != nil { marked.insert(group.keeper) }
        result?.duplicates[index].keeper = file.id
    }

    // MARK: Apply and undo

    func apply(_ items: [FileItem]) async {
        guard let folder, let result, !isBusy else { return }
        let trashing = Set(items.map(\.id))
        var keepers: [FileItem.ID: FileItem] = [:]
        for group in result.duplicates {
            let staying = group.files.filter { !trashing.contains($0.id) }
            guard let keeper = staying.first(where: { $0.id == group.keeper }) ?? staying.first else { continue }
            for file in group.files where file.id != keeper.id { keepers[file.id] = keeper }
        }

        progress = ScanProgress(label: "Moving \(items.count.formatted()) items to the Trash…")
        do {
            let outcome = try await Task.detached { [keepers] in
                try FileMover.trash(items, keepers: keepers, root: folder)
            }.value
            removeFromResult(outcome.done)
            message = report("Moved \(outcome.done.count.formatted()) items to the Trash.", outcome.problems)
        } catch {
            message = "Nothing was changed. \(error.localizedDescription)"
        }
        canUndo = FileRestorer.canUndo
        progress = nil
    }

    func undo() async { await restore { try FileRestorer.undoLast() } }

    func restore(_ ids: Set<String>, from past: PastApply) async {
        await restore { try FileRestorer.undo(past.file, only: ids) }
    }

    private func restore(_ work: @escaping @Sendable () throws -> Outcome) async {
        guard !isBusy else { return }
        progress = ScanProgress(label: "Restoring files…")
        do {
            let outcome = try await Task.detached { try work() }.value
            result = nil  // out of date now, so ask for a new scan
            marked = []
            message = report("Restored \(outcome.done.count.formatted()) items.", outcome.problems)
        } catch {
            message = error.localizedDescription
        }
        canUndo = FileRestorer.canUndo
        progress = nil
    }

    private func removeFromResult(_ ids: Set<FileItem.ID>) {
        guard var updated = result else { return }
        // Files inside a folder that moved are gone from their old place too.
        let movedFolders = updated.folders.filter { ids.contains($0.id) }.map { $0.id + "/" }
        func isGone(_ file: FileItem) -> Bool {
            ids.contains(file.id) || movedFolders.contains { file.id.hasPrefix($0) }
        }
        marked.subtract(ids)
        updated.folders.removeAll(where: isGone)
        updated.files.removeAll(where: isGone)
        updated.junk.removeAll(where: isGone)
        updated.duplicates = updated.duplicates.compactMap { group in
            var group = group
            group.files.removeAll(where: isGone)
            guard group.files.count > 1 else { return nil }
            if !group.files.contains(where: { $0.id == group.keeper }) { group.keeper = group.files[0].id }
            return group
        }
        result = updated
    }

    private func report(_ summary: String, _ problems: [String]) -> String {
        guard !problems.isEmpty else { return summary }
        let more = problems.count > 8 ? ["…and \(problems.count - 8) more"] : []
        return ([summary, "", "Needs attention:"] + problems.prefix(8) + more).joined(separator: "\n")
    }
}
