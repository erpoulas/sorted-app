import Foundation
import UniformTypeIdentifiers

/// Finds whole folders that can be moved in one piece without breaking anything.
enum MovableFolders {
    /// Where loose files and folders pile up: the chosen folder, plus Downloads and so on if it contains them.
    static func looseLocations(root: URL) -> [URL] {
        [root] + ["Downloads", "Desktop", "Documents"].map { root.appending(path: $0) }
    }

    static func find(root: URL) throws -> [FileItem] {
        var folders: [FileItem] = []
        for location in looseLocations(root: root) {
            // The folders directly in a home folder (Music, Pictures…) belong there.
            if location.deletingLastPathComponent().path == "/Users" { continue }
            let children = (try? FileManager.default.contentsOfDirectory(
                at: location, includingPropertiesForKeys: Array(FolderScanner.keys), options: .skipsHiddenFiles)) ?? []
            for url in children {
                try Task.checkCancellation()
                guard let values = try? url.resourceValues(forKeys: FolderScanner.keys),
                    values.isDirectory == true, values.isPackage != true,
                    !["sorted", "downloads", "desktop", "documents"].contains(url.lastPathComponent.lowercased()),
                    !FolderScanner.isJunk(url.lastPathComponent, isFolder: true), !mustStay(url)
                else { continue }
                let files = visibleFiles(in: url)
                guard !files.isEmpty else { continue }
                let images = files.filter { UTType(filenameExtension: $0.pathExtension)?.conforms(to: .image) == true }
                folders.append(FileItem(
                    url: url, size: FolderScanner.folderSize(url), type: "Folder", created: values.creationDate,
                    modified: values.contentModificationDate, isFolder: true, isMostlyImages: images.count * 2 > files.count,
                    hasCode: files.contains(where: CodeFolders.isCodeFile)))
            }
        }
        return folders
    }

    /// Code repositories, app and game projects, and anything with linked project files break or lose links if they move.
    private static func mustStay(_ folder: URL) -> Bool {
        let contents = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)
        while let url = contents?.nextObject() as? URL {
            let name = url.lastPathComponent.lowercased()
            if [".git", "node_modules", "projectsettings", "project.godot", "blenderkit_data"].contains(name)
                || name.range(of: #"\.(xcodeproj|app|uproject)$"#, options: .regularExpression) != nil
                || FileItem.isLinkedProject(url) {
                return true
            }
        }
        return false
    }

    static func visibleFiles(in folder: URL) -> [URL] {
        let contents = FileManager.default.enumerator(
            at: folder, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles, .skipsPackageDescendants])
        var files: [URL] = []
        while let url = contents?.nextObject() as? URL {
            if (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true, !FolderScanner.isCloudOnly(url) { files.append(url) }
        }
        return files
    }
}
