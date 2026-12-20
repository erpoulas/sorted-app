import Foundation

/// The files a person has in a folder, ready to compare with another folder.
struct ProjectFiles: Sendable {
    struct Entry: Sendable {
        let url: URL
        let size: Int64?  // nil if it can't be compared, so it never counts as the same
        let modified: Date?
    }

    let folder: FileItem
    let entries: [String: Entry]  // by place in the folder
    let lastChanged: Date

    init(folder: FileItem, files: [Entry]) {
        self.folder = folder
        // "HW 1/HW 1/notebook" and "hw1/notebook" are in the same place, so skip folders that only hold a folder.
        var base = folder.url.pathComponents.count
        let parts = files.map(\.url.pathComponents)
        while let name = parts.first?.dropFirst(base).first, parts.allSatisfy({ $0.count > base + 1 && $0[base] == name }) { base += 1 }
        entries = Dictionary(zip(parts.map { $0.dropFirst(base).joined(separator: "/") }, files)) { first, _ in first }
        lastChanged = files.compactMap(\.modified).max() ?? .distantPast
    }

    // MARK: Code folders

    /// Folders that tools fill by themselves.
    private static let generatedFolders: Set<String> = [
        "node_modules", "build", "dist", "out", "target", "bin", "obj", "venv", "env", "__pycache__", "deriveddata", "pods",
    ]

    /// What someone wrote in a code folder, without downloaded packages, build results and hidden files.
    static func handmadeFiles(inCodeFolder folder: URL) -> [Entry] {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isRegularFileKey, .fileSizeKey, .contentModificationDateKey]
        let contents = FileManager.default.enumerator(
            at: folder, includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles)
        var entries: [Entry] = []
        while let url = contents?.nextObject() as? URL {
            guard let values = try? url.resourceValues(forKeys: keys) else { continue }
            if values.isDirectory == true, generatedFolders.contains(url.lastPathComponent.lowercased()) {
                contents?.skipDescendants()
            }
            guard values.isRegularFile == true, let size = values.fileSize, size > 0 else { continue }
            entries.append(Entry(
                url: url, size: FolderScanner.isCloudOnly(url) ? nil : Int64(size), modified: values.contentModificationDate))
        }
        return entries
    }
}
