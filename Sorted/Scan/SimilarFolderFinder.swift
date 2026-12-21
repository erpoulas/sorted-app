import Foundation

/// What is different in a folder, next to the first one in its group.
struct FolderComparison: Sendable {
    let firstName: String
    var same: [String] = []
    var changed: [String] = []  // in both folders, but not the same inside
    var onlyHere: [String] = []  // gone for good if this folder goes
    var onlyInFirst: [String] = []
}

/// Folders that look like versions of the same thing. The one with the newest file is first.
struct SimilarFolderGroup: Identifiable, Sendable {
    var files: [FileItem]
    var comparisons: [FileItem.ID: FolderComparison]  // every folder except the first
    var id: String { files.first?.id ?? "" }

    func comparison(for folder: FileItem) -> FolderComparison? { comparisons[folder.id] }

    /// True if each of these copies is in a different folder of this group, so the folders already cover them.
    func covers(_ copies: [FileItem]) -> Bool {
        let holders = copies.map { copy in files.firstIndex { copy.id.hasPrefix($0.id + "/") } }
        return !holders.contains(nil) && Set(holders).count == copies.count
    }
}

/// Finds folders that are nearly the same. They are never marked Trash automatically, because the
/// differences may be someone's work.
enum SimilarFolderFinder {
    private struct Project {
        let folder: FileItem
        let contents: [String: String]  // what is in each file, as a code that is equal for equal files
    }

    static func find(
        among folders: [ProjectFiles], hashes: FileHashes, progress: (ScanProgress) -> Void
    ) throws -> [SimilarFolderGroup] {
        let newestFirst = folders.filter { $0.entries.count > 1 }.sorted { ($0.lastChanged, $1.folder.id) > ($1.lastChanged, $0.folder.id) }
        let projects = try readContents(of: newestFirst, hashes: hashes, progress: progress)
        // Only folders that share a file are compared, so a big disk doesn't mean comparing everything with everything.
        var holders: [String: [Int]] = [:]
        for (index, project) in projects.enumerated() {
            for content in Set(project.contents.values) { holders[content, default: []].append(index) }
        }
        var used: Set<Int> = []
        var groups: [SimilarFolderGroup] = []
        for (index, first) in projects.enumerated() {
            try Task.checkCancellation()
            progress(.counting("Comparing folders", index + 1, of: projects.count))
            guard !used.contains(index) else { continue }  // already in a group
            let neighbours = Set(first.contents.values.flatMap { holders[$0] ?? [] }).subtracting(used).filter { $0 > index }
            var group = SimilarFolderGroup(files: [first.folder], comparisons: [:])
            for other in neighbours.sorted() {
                let project = projects[other]
                guard !group.files.contains(where: { isOneInsideTheOther($0, project.folder) }) else { continue }
                // Counting files is quick, so folders of very different sizes are ruled out before the slow comparison.
                guard haveCloseSizes(project, first) else { continue }
                let comparison = compare(project.contents, with: first)
                guard isSimilar(comparison, project, first) else { continue }
                group.files.append(project.folder)
                group.comparisons[project.folder.id] = comparison
                used.insert(other)
            }
            if group.files.count > 1 { groups.append(group) }
        }
        return outermost(groups).sorted { $0.id.localizedStandardCompare($1.id) == .orderedAscending }
    }

    // MARK: Reading

    /// Only files that share their size with another file are read, because the rest can't have a match.
    private static func readContents(
        of folders: [ProjectFiles], hashes: FileHashes, progress: (ScanProgress) -> Void
    ) throws -> [Project] {
        var pathsBySize: [Int64: Set<String>] = [:]
        for entry in folders.flatMap(\.entries.values) {
            if let size = entry.size { pathsBySize[size, default: []].insert(entry.url.path) }
        }
        var known: [String: String] = [:]  // a file counts for every folder around it, but is read once
        return try folders.enumerated().map { index, folder in
            progress(.counting("Reading folders", index + 1, of: folders.count))
            return Project(folder: folder.folder, contents: try folder.entries.mapValues { entry in
                try Task.checkCancellation()
                let path = entry.url.path
                if let content = known[path] { return content }
                let hasMatch = entry.size.map { pathsBySize[$0, default: []].count > 1 } ?? false
                let content = (hasMatch ? try? hashes.hash(of: entry.url) : nil) ?? "no match: \(path)"
                known[path] = content
                return content
            })
        }
    }

    // MARK: Comparing

    private static func compare(_ files: [String: String], with first: Project) -> FolderComparison {
        let contents = Set(files.values), firstContents = Set(first.contents.values)
        var comparison = FolderComparison(firstName: first.folder.url.lastPathComponent)
        for (path, content) in files.sorted(by: { $0.key < $1.key }) {
            if firstContents.contains(content) {
                comparison.same.append(path)  // also if it was moved or renamed
            } else if first.contents[path] != nil {
                comparison.changed.append(path)
            } else {
                comparison.onlyHere.append(path)
            }
        }
        comparison.onlyInFirst = first.contents.filter { files[$0.key] == nil && !contents.contains($0.value) }.map(\.key).sorted()
        pairUpRenamedFiles(in: &comparison)
        return comparison
    }

    /// "Homework_6_Lastname.ipynb" and "Homework_6_Lee.ipynb" are one file that was renamed and filled in.
    /// Files are only paired when each is the one file of its kind on its side, so there's no guessing.
    static func pairUpRenamedFiles(in comparison: inout FolderComparison) {
        // Sorting the names into buckets first means each name is looked at once, instead of being checked
        // against every other name. Two folders of 3,000 files used to take minutes this way.
        let here = Dictionary(grouping: comparison.onlyHere, by: likeness)
        let first = Dictionary(grouping: comparison.onlyInFirst, by: likeness)
        var pairedHere: Set<String> = [], pairedFirst: Set<String> = []
        for (key, paths) in here {
            guard key != nil, paths.count == 1, let match = first[key], match.count == 1 else { continue }
            pairedHere.insert(paths[0])
            pairedFirst.insert(match[0])
        }
        comparison.changed += comparison.onlyHere.filter(pairedHere.contains)
        comparison.onlyHere.removeAll(where: pairedHere.contains)
        comparison.onlyInFirst.removeAll(where: pairedFirst.contains)
    }

    /// Names are alike when they have the same type and start with the same five letters, capitals aside.
    /// Alike names get the same answer here. Names shorter than five letters are never alike, so they get nil.
    private static func likeness(_ path: String) -> String? {
        let url = URL(fileURLWithPath: path.lowercased())
        let name = url.lastPathComponent
        return name.count >= 5 ? url.pathExtension + "/" + name.prefix(5) : nil
    }

    // MARK: Deciding

    /// How much of the smaller folder is also in the other one. A changed file counts for half.
    /// Folders named like versions of each other, such as "maze" and "maze copy", need less proof.
    private static func isSimilar(_ comparison: FolderComparison, _ one: Project, _ other: Project) -> Bool {
        let (smaller, bigger) = one.contents.count < other.contents.count ? (one, other) : (other, one)
        guard !comparison.same.isEmpty, haveCloseSizes(one, other),
            !hasMatchesInOneSubfolder(of: bigger, smaller) else { return false }
        let shared = comparison.same.count + comparison.changed.count
        let smallerCount = shared + min(comparison.onlyHere.count, comparison.onlyInFirst.count)
        let score = (Double(comparison.same.count) + Double(comparison.changed.count) / 2) / Double(smallerCount)
        return score >= (haveSameName(one.folder, other.folder) ? 0.35 : 0.65)
    }

    /// A folder with more than five times the files of the other one is too different to be a version of it.
    private static func haveCloseSizes(_ one: Project, _ other: Project) -> Bool {
        let (smaller, bigger) = one.contents.count < other.contents.count ? (one, other) : (other, one)
        return bigger.contents.count <= smaller.contents.count * 5
    }

    /// Then it's that subfolder that looks like the smaller one, not the whole folder: "hw1" isn't like "AI" just
    /// because "AI" has its own "hw1".
    private static func hasMatchesInOneSubfolder(of bigger: Project, _ smaller: Project) -> Bool {
        let wanted = Set(smaller.contents.values)
        let matches = bigger.contents.filter { wanted.contains($0.value) }.map { $0.key.split(separator: "/") }
        guard let subfolder = matches.first?.first, matches.allSatisfy({ $0.count > 1 && $0[0] == subfolder }) else { return false }
        // Unless the smaller folder keeps them in the same subfolder.
        return !smaller.contents.keys.contains { $0.hasPrefix(subfolder + "/") }
    }

    private static func haveSameName(_ first: FileItem, _ second: FileItem) -> Bool {
        VersionFinder.documentName(first.url).lowercased() == VersionFinder.documentName(second.url).lowercased()
    }

    private static func isOneInsideTheOther(_ first: FileItem, _ second: FileItem) -> Bool {
        first.id.hasPrefix(second.id + "/") || second.id.hasPrefix(first.id + "/")
    }

    /// If "School" and "Backup" are similar, the similar folders inside them don't need mentioning too.
    private static func outermost(_ groups: [SimilarFolderGroup]) -> [SimilarFolderGroup] {
        groups.filter { group in !groups.contains { $0.id != group.id && $0.covers(group.files) } }
    }
}
