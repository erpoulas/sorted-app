import AppKit
import Observation

/// The state of the app: the chosen folder, the current step and what is ticked.

@MainActor @Observable
final class AppModel {
    private(set) var step = WizardStep.chooseFolder
    private(set) var summary = CleanupSummary()
    private(set) var folder: URL?
    private(set) var progress: ScanProgress?  // non-nil while busy
    private(set) var result: ScanResult? { didSet { if result == nil { sort.reset() } } }
    let sort = SortModel()
    private(set) var canUndo = FileRestorer.canUndo
    var marked: Set<FileItem.ID> = []
    private(set) var documentCopies: Set<FileItem.ID> = []  // copies that are documents, or folders with some inside
    private var stayingFolders: Set<FileItem.ID> = []  // files can be sorted into these
    var bigFileMB = 100
    var message: String?

    private var scanTask: Task<ScanResult, Error>?
    private static let bookmarkKey = "folderBookmark"

    var isBusy: Bool { progress != nil }
    var isScanning: Bool { scanTask != nil }

    private let settings: UserDefaults

    init(settings: UserDefaults = .standard) {
        self.settings = settings
        restoreFolder()
    }

    // MARK: Folder

    /// Asks for a folder, opening at `suggestion` if there is one. False if the person cancelled.
    func chooseFolder(startingAt suggestion: CommonFolder? = nil) -> Bool {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "Choose"
        if let suggestion { panel.directoryURL = suggestion.url }
        panel.message = "Choose the folder to clean up"
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        remember(url)
        open(url)
        return true
    }

    /// Opens a folder that was dragged onto the window. False if it was anything else.
    func openDropped(_ urls: [URL]) -> Bool {
        guard !isBusy, urls.count == 1, let url = urls.first,
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey]),
            values.isDirectory == true, values.isPackage != true
        else { return false }
        remember(url)
        open(url)
        return true
    }

    /// Opens and scans a made-up messy folder. The real folder from last time is still remembered.
    func practice() async {
        guard !isBusy else { return }
        do {
            open(try PracticeFolder.makeFresh())
            await scan()
        } catch {
            message = error.localizedDescription
        }
    }

    var isPractising: Bool { folder.map(PracticeFolder.contains) ?? false }

    /// So the same folder is ready the next time the app opens.
    private func remember(_ url: URL) {
        do {
            let bookmark = try url.bookmarkData(options: .withSecurityScope)
            settings.set(bookmark, forKey: Self.bookmarkKey)
        } catch {
            message = "Sorted can use this folder now, but won't remember it: \(error.localizedDescription)"
        }
    }

    private func restoreFolder() {
        guard let bookmark = settings.data(forKey: Self.bookmarkKey) else { return }
        var stale = false
        guard let url = try? URL(
            resolvingBookmarkData: bookmark, options: .withSecurityScope, bookmarkDataIsStale: &stale)
        else { return }
        open(url)
        if stale, let fresh = try? url.bookmarkData(options: .withSecurityScope) {
            settings.set(fresh, forKey: Self.bookmarkKey)
        }
    }

    func open(_ url: URL) {
        folder?.stopAccessingSecurityScopedResource()
        _ = url.startAccessingSecurityScopedResource()
        folder = url
        startOver()
    }

    // MARK: Steps

    func startOver() {
        result = nil
        marked = []
        summary = CleanupSummary()
        step = .chooseFolder
    }

    /// Moves on without changing anything in this step.
    func continueToNextStep() {
        step = WizardStep(rawValue: step.rawValue + 1) ?? .done
    }

    func goBackToCleanUp() {
        sort.reset()
        step = .cleanUp
    }

    func showSortedFiles() {
        guard let folder else { return }
        let sorted = folder.appending(path: "Sorted")  // not made if everything went into folders that were already there
        NSWorkspace.shared.activateFileViewerSelecting([FileManager.default.fileExists(atPath: sorted.path) ? sorted : folder])
    }

    // MARK: Scan

    func scan() async {
        guard let folder, !isBusy else { return }
        startOver()
        progress = ScanProgress(label: "Starting…")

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
            documentCopies = Set((found.duplicates + found.duplicateFolders).flatMap(\.files).filter(Documents.isPart).map(\.id))
            marked = Set(suggestedTrash(in: found).map(\.id))
            result = found
            stayingFolders = Set(foldersThatCanStay.filter { ExistingFolder.hasClearName($0.url.lastPathComponent) }.map(\.id))
            step = .cleanUp
        } catch is CancellationError {
        } catch {
            message = error.localizedDescription
        }
        scanTask = nil
        progress = nil
    }

    /// What starts on Trash: things that are safe to lose. Everything else waits for a person to choose.
    private func suggestedTrash(in found: ScanResult) -> [FileItem] {
        let copies = (found.duplicates + found.duplicateFolders).filter { !$0.files[0].linksToNearbyFiles }
        let installers = found.installers.filter(\.isInstalled).map(\.file)
        let loose = (DuplicateFolderFinder.extraCopies(in: copies) + installers).filter(isLoose)
        return (found.junk + loose).filter { !Documents.isPart(of: $0) }
    }

    /// Not tucked into a subfolder. A subfolder may need its own copy of a file, so those are never pre-ticked.
    func isLoose(_ file: FileItem) -> Bool {
        guard let folder else { return false }
        let parent = file.url.deletingLastPathComponent().path
        return MovableFolders.looseLocations(root: folder).contains { $0.path == parent }
    }

    func cancelScan() { scanTask?.cancel() }

    // MARK: Sort

    /// Loose files, plus folders that can move as one piece. Linked projects never move.
    var sortableItems: [FileItem] { sortableFiles + (result?.folders ?? []).filter { !stays($0) } }

    /// Folders that could hold other files too. Code would only get mixed up.
    var foldersThatCanStay: [FileItem] {
        (result?.folders ?? []).filter { !$0.hasCode }
            .sorted { $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent) == .orderedAscending }
    }

    func stays(_ folder: FileItem) -> Bool { stayingFolders.contains(folder.id) }

    func setStays(_ folder: FileItem, _ on: Bool) {
        if on { stayingFolders.insert(folder.id) } else { stayingFolders.remove(folder.id) }
    }

    /// Where files can go without making a new folder.
    var existingFolders: [ExistingFolder] {
        guard let folder else { return [] }
        return foldersThatCanStay.filter(stays).map { ExistingFolder($0.url) } + ExistingFolder.fromLastSort(in: folder)
    }

    private var sortableFiles: [FileItem] {
        (result?.files ?? []).filter { isLoose($0) && !$0.linksToNearbyFiles }
    }

    func applySort() async {
        guard let folder, !isBusy else { return }
        let moves = sort.moves(in: folder)
        progress = ScanProgress(label: "Moving \(moves.count.formatted()) items…")
        do {
            let outcome = try await Task.detached { try FileMover.move(moves, root: folder) }.value
            sort.remove(outcome.done)
            removeFromResult(outcome.done)
            summary.movedCount += outcome.done.count
            message = problemReport(outcome.problems)
            step = .done
        } catch {
            message = "Nothing was changed. \(error.localizedDescription)"
        }
        canUndo = FileRestorer.canUndo
        progress = nil
    }

    // MARK: Review

    var duplicates: [DuplicateGroup] { result?.duplicates ?? [] }
    var duplicateFolders: [DuplicateGroup] { result?.duplicateFolders ?? [] }
    var similarFolders: [SimilarFolderGroup] { result?.similarFolders ?? [] }
    var installers: [Installer] { result?.installers ?? [] }
    var versions: [VersionGroup] { result?.versions ?? [] }

    var bigFiles: [FileItem] {
        let threshold = Int64(max(1, bigFileMB)) * 1_000_000
        let installers = Set(installers.map(\.id))  // they have their own list
        return (result?.files ?? []).prefix { $0.size >= threshold }  // already largest first
            .filter { !installers.contains($0.id) }
    }

    /// Pictures stay put by default when a linked project might be using them.
    var hasLinkedProjects: Bool { (result?.files ?? []).contains(where: \.linksToNearbyFiles) }

    /// Ticked items that the Clean tab shows. Apply never trashes anything that isn't listed there.
    var cleanSelection: [FileItem] {
        selected((duplicateFolders + duplicates).flatMap(\.files) + similarFolders.flatMap(\.files) + versions.flatMap(\.files)
            + installers.map(\.file) + (result?.junk ?? []) + bigFiles)
    }

    private func selected(_ items: [FileItem]) -> [FileItem] {
        var seen: Set<FileItem.ID> = []
        return items.filter { marked.contains($0.id) && seen.insert($0.id).inserted }
    }

    func setMarked(_ items: [FileItem], _ on: Bool) {
        if on { marked.formUnion(items.map(\.id)) } else { marked.subtract(items.map(\.id)) }
    }

    // MARK: Apply and undo

    func apply(_ items: [FileItem]) async {
        guard let folder, let result, !isBusy else { return }
        let trashing = Set(items.map(\.id))
        var keepers: [FileItem.ID: FileItem] = [:]
        for group in result.duplicates + result.duplicateFolders {
            let staying = group.files.filter { !trashing.contains($0.id) }
            guard let keeper = staying.first(where: { $0.id == group.keeper }) ?? staying.first else { continue }
            for file in group.files where file.id != keeper.id { keepers[file.id] = keeper }
        }

        progress = ScanProgress(label: "Moving \(items.count.formatted()) items to the Trash…")
        do {
            let outcome = try await Task.detached { [keepers] in
                try FileMover.trash(items, keepers: keepers, root: folder)
            }.value
            summary.trashedCount += outcome.done.count
            summary.trashedBytes += items.filter { outcome.done.contains($0.id) }.reduce(0) { $0 + $1.size }
            removeFromResult(outcome.done)
            message = problemReport(outcome.problems)
            step = .sort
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
            startOver()  // the scan is out of date now
            message = ["Put back \(outcome.done.count.formatted()) items.", problemReport(outcome.problems)]
                .compactMap { $0 }.joined(separator: "\n\n")
        } catch {
            message = error.localizedDescription
        }
        canUndo = FileRestorer.canUndo
        progress = nil
    }

    private func removeFromResult(_ ids: Set<FileItem.ID>) {
        guard var updated = result else { return }
        // Files inside a folder that moved are gone from their old place too.
        let movedFolders = (updated.folders + updated.duplicateFolders.flatMap(\.files) + updated.similarFolders.flatMap(\.files))
            .filter { ids.contains($0.id) }.map { $0.id + "/" }
        func isGone(_ file: FileItem) -> Bool {
            ids.contains(file.id) || movedFolders.contains { file.id.hasPrefix($0) }
        }
        marked.subtract(ids)
        updated.folders.removeAll(where: isGone)
        updated.files.removeAll(where: isGone)
        updated.junk.removeAll(where: isGone)
        updated.codeFolders.removeAll(where: isGone)
        updated.installers.removeAll { isGone($0.file) }
        updated.versions = updated.versions.compactMap { group in
            let left = group.files.filter { !isGone($0) }
            return left.count > 1 ? VersionGroup(name: group.name, files: left) : nil
        }
        updated.similarFolders = updated.similarFolders.compactMap { group in
            var group = group
            // The others were compared with the newest folder, so without it there is nothing left to say.
            guard let newest = group.files.first, !isGone(newest) else { return nil }
            group.files.removeAll(where: isGone)
            return group.files.count > 1 ? group : nil
        }
        func stillDuplicated(_ group: DuplicateGroup) -> DuplicateGroup? {
            var group = group
            group.files.removeAll(where: isGone)
            guard group.files.count > 1 else { return nil }
            if !group.files.contains(where: { $0.id == group.keeper }) { group.keeper = group.files[0].id }
            return group
        }
        updated.duplicates = updated.duplicates.compactMap(stillDuplicated)
        updated.duplicateFolders = updated.duplicateFolders.compactMap(stillDuplicated)
        result = updated
    }

    /// Nil if everything went well.
    private func problemReport(_ problems: [String]) -> String? {
        guard !problems.isEmpty else { return nil }
        let more = problems.count > 8 ? ["…and \(problems.count - 8) more"] : []
        return (["Needs attention:"] + problems.prefix(8) + more).joined(separator: "\n")
    }
}
