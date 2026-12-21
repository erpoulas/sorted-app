import Foundation

/// Finds whole folders that are exact copies of each other.
enum DuplicateFolderFinder {
    static func find(
        among folders: [ProjectFiles], root: URL, hashes: FileHashes, progress: (ScanProgress) -> Void
    ) throws -> [DuplicateGroup] {
        // Comparing names and sizes is quick, so contents are only read when those already match.
        // Folders with a different number of files can't match either, so most are never listed in full.
        let sameShape = Dictionary(grouping: folders) { [Int64($0.entries.count), $0.entries.values.compactMap(\.size).reduce(0, +)] }
            .values.filter { $0.count > 1 }.flatMap { $0 }
        let readable = sameShape.map(\.folder).compactMap { folder in
            FolderContents.listing(of: folder.url).map { (folder: folder, listing: $0) }
        }.filter { !$0.listing.isEmpty }
        let lookAlikes = Dictionary(grouping: readable, by: \.listing).values.filter { $0.count > 1 }.flatMap { $0 }

        var byContents: [String: [FileItem]] = [:]
        for (index, (folder, listing)) in lookAlikes.enumerated() {
            try Task.checkCancellation()
            progress(.counting("Looking for copied folders", index + 1, of: lookAlikes.count))
            guard let hash = try? FolderContents.sha256(of: folder.url, listing: listing, hashes: hashes) else { continue }
            byContents[hash, default: []].append(folder)
        }
        let groups = byContents.filter { $0.value.count > 1 }.map { DuplicateFinder.group(id: $0, $1, root: root) }
        return outermost(groups).sorted { $0.files[0].size > $1.files[0].size }
    }

    /// The copies that would go, leaving out the one to keep.
    static func extraCopies(in groups: [DuplicateGroup]) -> [FileItem] {
        groups.flatMap { group in group.files.filter { $0.id != group.keeper } }
    }

    /// If two copies of "School" each contain "Lab", only "School" needs mentioning.
    private static func outermost(_ groups: [DuplicateGroup]) -> [DuplicateGroup] {
        let extras = extraCopies(in: groups).map { $0.id + "/" }
        return groups.filter { group in !group.files.contains { file in extras.contains { file.id.hasPrefix($0) } } }
    }
}
