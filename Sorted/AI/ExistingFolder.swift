import Foundation

/// A folder that was already there before sorting, which files can go into.
struct ExistingFolder: Identifiable, Hashable, Sendable {
    let name: String
    let url: URL
    let examples: [String]  // the names of a few files inside, to show the AI what it's for

    var id: String { url.path }
}

extension ExistingFolder {
    init(_ url: URL) {
        self.init(name: url.lastPathComponent, url: url, examples: MovableFolders.visibleFiles(in: url).prefix(5).map(\.lastPathComponent))
    }

    /// The folders made by an earlier sort, so doing it again adds to them.
    static func fromLastSort(in root: URL) -> [ExistingFolder] {
        let children = try? FileManager.default.contentsOfDirectory(
            at: root.appending(path: "Sorted"), includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles)
        return (children ?? [])
            .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true }
            .filter { $0.lastPathComponent != FolderNames.unsorted }
            .map { ExistingFolder($0) }
    }

    /// False for names like "New Folder (2)", "stuff" or "Trip copy", which are usually part of the mess.
    static func hasClearName(_ name: String) -> Bool {
        name.range(
            of: #"^(new folder|untitled( folder)?|folder|stuff|random|misc|temp|tmp|other|things)[ _-]*\d*$|copy( \d+)?$|\(\d+\)$"#,
            options: [.regularExpression, .caseInsensitive]) == nil
    }

    /// The folder that a path like "Taxes/2024" starts in. A Mac ignores capitals in folder names, so this does too.
    static func find(for path: String, in folders: [ExistingFolder]) -> ExistingFolder? {
        let top = path.split(separator: "/").first?.lowercased()
        return folders.first { $0.name.lowercased() == top }
    }

    static func matchingCapitals(of path: String, in folders: [ExistingFolder]) -> String {
        guard let folder = find(for: path, in: folders) else { return path }
        return ([folder.name] + path.split(separator: "/").dropFirst().map(String.init)).joined(separator: "/")
    }
}
