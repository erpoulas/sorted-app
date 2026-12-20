import Foundation

/// The files a person made in a code folder, without downloaded packages, build results and hidden files.
struct ProjectFiles: Sendable {
    let folder: FileItem
    let sizes: [String: Int]  // each file's place in the folder
    let lastChanged: Date

    private static let generatedFolders: Set<String> = [
        "node_modules", "build", "dist", "out", "target", "bin", "obj", "venv", "env", "__pycache__", "deriveddata", "pods",
    ]

    init(of folder: FileItem) {
        self.folder = folder
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isRegularFileKey, .fileSizeKey, .contentModificationDateKey]
        let contents = FileManager.default.enumerator(
            at: folder.url, includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles)
        var sizes: [String: Int] = [:]
        var lastChanged = Date.distantPast
        while let url = contents?.nextObject() as? URL {
            guard let values = try? url.resourceValues(forKeys: keys) else { continue }
            if values.isDirectory == true, Self.generatedFolders.contains(url.lastPathComponent.lowercased()) {
                contents?.skipDescendants()
            }
            guard values.isRegularFile == true, let size = values.fileSize, size > 0 else { continue }
            sizes[String(url.path.dropFirst(folder.url.path.count + 1))] = size
            lastChanged = max(lastChanged, values.contentModificationDate ?? .distantPast)
        }
        self.sizes = sizes
        self.lastChanged = lastChanged
    }

    /// A code for what is in each file, so equal files have equal codes. Only files whose size also turns up in
    /// another folder need reading, because the rest can't have a match.
    func fingerprints(sharedSizes: Set<Int>) throws -> [String: String] {
        var fingerprints: [String: String] = [:]
        for (path, size) in sizes {
            try Task.checkCancellation()
            let url = folder.url.appending(path: path)
            let hash = sharedSizes.contains(size) && !FolderScanner.isCloudOnly(url) ? try? DuplicateFinder.sha256(of: url) : nil
            fingerprints[path] = hash ?? "no match: \(url.path)"
        }
        return fingerprints
    }
}
