import Foundation

/// Where something is, starting from the chosen folder: ["Downloads", "School", "essay.docx"].
enum FolderPath {
    static func names(to url: URL, root: URL?) -> [String] {
        guard let root, url.path.hasPrefix(root.path + "/") else {
            return [url.deletingLastPathComponent().lastPathComponent, url.lastPathComponent]
        }
        return [root.lastPathComponent] + url.path.dropFirst(root.path.count).split(separator: "/").map(String.init)
    }

    /// Every folder on the way there, starting with the chosen one.
    static func folders(to url: URL, root: URL?) -> [URL] {
        let parentCount = names(to: url, root: root).count - 1
        var folders = [url.deletingLastPathComponent()]
        while folders.count < parentCount { folders.insert(folders[0].deletingLastPathComponent(), at: 0) }
        return folders
    }
}
