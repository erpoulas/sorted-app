import Foundation

/// What is different in a folder, next to the newest folder like it.
struct FolderComparison: Sendable {
    var same: [String] = []
    var changed: [String] = []  // in both folders, but not the same inside
    var onlyHere: [String] = []  // gone for good if this folder goes
    var onlyInNewest: [String] = []
}

/// Code folders that look like versions of the same project. Newest first.
struct SimilarFolderGroup: Identifiable, Sendable {
    var files: [FileItem]
    var comparisons: [FileItem.ID: FolderComparison]  // every folder except the newest
    var id: String { files.first?.id ?? "" }

    func comparison(for folder: FileItem) -> FolderComparison? { comparisons[folder.id] }
}

/// Finds code folders that are nearly the same. They are never marked Trash automatically, because the
/// differences may be someone's work.
enum SimilarFolderFinder {
    static func find(among folders: [FileItem]) throws -> [SimilarFolderGroup] {
        let projects = folders.map(ProjectFiles.init).filter { $0.sizes.count > 1 }
            .sorted { ($0.lastChanged, $1.folder.id) > ($1.lastChanged, $0.folder.id) }
        let sharedSizes = sizesInSeveralFolders(projects)
        var remaining = try projects.map { (folder: $0.folder, files: try $0.fingerprints(sharedSizes: sharedSizes)) }
        var groups: [SimilarFolderGroup] = []
        while !remaining.isEmpty {
            try Task.checkCancellation()
            let newest = remaining.removeFirst()
            var group = SimilarFolderGroup(files: [newest.folder], comparisons: [:])
            remaining.removeAll { other in
                let comparison = compare(other.files, withNewest: newest.files)
                guard isSimilar(comparison, haveSameName: haveSameName(newest.folder, other.folder)) else { return false }
                group.files.append(other.folder)
                group.comparisons[other.folder.id] = comparison
                return true
            }
            if group.files.count > 1 { groups.append(group) }
        }
        return groups.sorted { $0.id.localizedStandardCompare($1.id) == .orderedAscending }
    }

    private static func sizesInSeveralFolders(_ projects: [ProjectFiles]) -> Set<Int> {
        var folderCounts: [Int: Int] = [:]
        for project in projects {
            for size in Set(project.sizes.values) { folderCounts[size, default: 0] += 1 }
        }
        return Set(folderCounts.filter { $0.value > 1 }.keys)
    }

    private static func compare(_ files: [String: String], withNewest newest: [String: String]) -> FolderComparison {
        let contents = Set(files.values), newestContents = Set(newest.values)
        var comparison = FolderComparison()
        for (path, content) in files.sorted(by: { $0.key < $1.key }) {
            if newestContents.contains(content) {
                comparison.same.append(path)  // also if it was moved or renamed
            } else if newest[path] != nil {
                comparison.changed.append(path)
            } else {
                comparison.onlyHere.append(path)
            }
        }
        comparison.onlyInNewest = newest.filter { files[$0.key] == nil && !contents.contains($0.value) }.map(\.key).sorted()
        return comparison
    }

    /// How much of the smaller folder is also in the other one. A changed file counts for half.
    /// Folders named like versions of each other, such as "maze" and "maze copy", need less proof.
    private static func isSimilar(_ comparison: FolderComparison, haveSameName: Bool) -> Bool {
        guard !comparison.same.isEmpty else { return false }
        let shared = comparison.same.count + comparison.changed.count
        let smallerCount = shared + min(comparison.onlyHere.count, comparison.onlyInNewest.count)
        let score = (Double(comparison.same.count) + Double(comparison.changed.count) / 2) / Double(smallerCount)
        return score >= (haveSameName ? 0.35 : 0.65)
    }

    private static func haveSameName(_ first: FileItem, _ second: FileItem) -> Bool {
        VersionFinder.documentName(first.url).lowercased() == VersionFinder.documentName(second.url).lowercased()
    }
}
