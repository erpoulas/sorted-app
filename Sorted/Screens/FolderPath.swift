import Foundation

/// Where something is, starting from the chosen folder: ["Downloads", "School", "essay.docx"].
enum FolderPath {
    static func names(to url: URL, root: URL?) -> [String] {
        guard let root, url.path.hasPrefix(root.path + "/") else {
            return [url.deletingLastPathComponent().lastPathComponent, url.lastPathComponent]
        }
        return [root.lastPathComponent] + url.path.dropFirst(root.path.count).split(separator: "/").map(String.init)
    }
}
