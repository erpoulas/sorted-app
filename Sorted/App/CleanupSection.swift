/// The lists on the Clean up step, in the order they are shown.
enum CleanupSection: String, CaseIterable, Identifiable {
    case copiedFolders = "Copied folders", similarFolders = "Similar folders", copies = "Copies"
    case oldVersions = "Old versions", installers = "App installers", junk = "Leftover junk", bigFiles = "Big files"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .copiedFolders: "folder.badge.plus"
        case .similarFolders: "folder.badge.questionmark"
        case .copies: "doc.on.doc"
        case .oldVersions: "clock"
        case .installers: "shippingbox"
        case .junk: "trash"
        case .bigFiles: "internaldrive"
        }
    }
}

extension AppModel {
    var filledSections: [CleanupSection] { CleanupSection.allCases.filter { count(in: $0) > 0 } }

    /// Everything listed in a section.
    func items(in section: CleanupSection) -> [FileItem] {
        switch section {
        case .copiedFolders: duplicateFolders.flatMap(\.files)
        case .similarFolders: similarFolders.flatMap(\.files)
        case .copies: duplicates.flatMap(\.files)
        case .oldVersions: versions.flatMap(\.files)
        case .installers: installers.map(\.file)
        case .junk: result?.junk ?? []
        case .bigFiles: bigFiles
        }
    }

    /// How many items there are to decide about. The best copy of something stays, so it isn't counted.
    func count(in section: CleanupSection) -> Int {
        switch section {
        case .copiedFolders: DuplicateFolderFinder.extraCopies(in: duplicateFolders).count
        case .copies: DuplicateFolderFinder.extraCopies(in: duplicates).count
        default: items(in: section).count
        }
    }

    /// The space that extra copies, junk and finished installers take up.
    /// Similar folders, old versions and big files may all be needed, so they don't count.
    var bytesToFree: Int64 {
        let folders = DuplicateFolderFinder.extraCopies(in: duplicateFolders)
        let files = DuplicateFolderFinder.extraCopies(in: duplicates) + items(in: .junk) + installers.filter(\.isInstalled).map(\.file)
        let outsideThoseFolders = files.filter { file in !folders.contains { file.id.hasPrefix($0.id + "/") } }
        return (folders + outsideThoseFolders).reduce(0) { $0 + $1.size }
    }
}

// MARK: Whole sections

extension AppModel {
    func keepAll(in section: CleanupSection) { setMarked(items(in: section), false) }

    /// Marks every extra exact copy Trash and leaves the best one. Documents wait for a person to choose.
    func trashExtras(in section: CleanupSection) {
        let groups = exactCopies(in: section)
        setMarked(groups.flatMap { group in group.files.filter { $0.id == group.keeper } }, false)
        setMarked(extrasToTrash(in: section), true)
    }

    func canTrashExtras(in section: CleanupSection) -> Bool {
        extrasToTrash(in: section).contains { !marked.contains($0.id) }
    }

    private func extrasToTrash(in section: CleanupSection) -> [FileItem] {
        DuplicateFolderFinder.extraCopies(in: exactCopies(in: section))
            .filter { !documentCopies.contains($0.id) && !$0.linksToNearbyFiles }
    }

    private func exactCopies(in section: CleanupSection) -> [DuplicateGroup] {
        switch section {
        case .copiedFolders: duplicateFolders
        case .copies: duplicates
        default: []
        }
    }
}
