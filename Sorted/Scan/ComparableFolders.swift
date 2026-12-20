import Foundation

/// Lists every folder worth comparing with others, at any depth, and what is in each.
enum ComparableFolders {
    static func find(in result: ScanResult, root: URL) -> [ProjectFiles] {
        let codeFolders = result.codeFolders.map { ($0, ProjectFiles.handmadeFiles(inCodeFolder: $0.url)) }
        let files = result.files.filter { $0.size > 0 }.map { ProjectFiles.Entry(url: $0.url, size: $0.size, modified: $0.modified) }
            + codeFolders.flatMap(\.1)
            + result.notCompared.map { ProjectFiles.Entry(url: $0, size: nil, modified: nil) }

        // Scanning stops at a code folder, so the folders inside one aren't compared by themselves.
        let codePaths = Set(result.codeFolders.map(\.id))
        let loosePaths = Set(MovableFolders.looseLocations(root: root).map(\.path))
        var filesByFolder: [String: [ProjectFiles.Entry]] = [:]
        for file in files {
            var parents: [String] = []
            var folder = file.url.deletingLastPathComponent()
            while folder.path.count > root.path.count {
                if codePaths.contains(folder.path) { parents.removeAll() }
                if !loosePaths.contains(folder.path) { parents.append(folder.path) }
                folder.deleteLastPathComponent()
            }
            for parent in parents { filesByFolder[parent, default: []].append(file) }
        }

        let codeItems = Dictionary(result.codeFolders.map { ($0.id, $0) }) { first, _ in first }
        return filesByFolder.compactMap { path, files in
            // If a folder holds only this one, the outer folder stands for both.
            let parent = (path as NSString).deletingLastPathComponent
            guard filesByFolder[parent]?.count != files.count else { return nil }
            return ProjectFiles(folder: codeItems[path] ?? item(path, files), files: files)
        }
    }

    private static func item(_ path: String, _ files: [ProjectFiles.Entry]) -> FileItem {
        FileItem(
            url: URL(fileURLWithPath: path, isDirectory: true), size: files.compactMap(\.size).reduce(0, +), type: "Folder",
            created: nil, modified: files.compactMap(\.modified).max(), isFolder: true,
            hasCode: files.contains { CodeFolders.isCodeFile($0.url) })
    }
}
