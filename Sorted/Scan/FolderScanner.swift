import Foundation

/// Read-only: nothing in here changes the disk. Call it off the main thread.
enum FolderScanner {
    static func scan(root: URL, progress: @Sendable (ScanProgress) -> Void) throws -> ScanResult {
        var result = try listFiles(root: root, progress: progress)
        result.files.sort { $0.size > $1.size }
        try DuplicateFinder.findDuplicates(in: &result, root: root, progress: progress)
        progress(ScanProgress(label: "Looking at folders…"))
        result.folders = try MovableFolders.find(root: root)
        return result
    }

    // MARK: Listing

    static let keys: Set<URLResourceKey> = [
        .isDirectoryKey, .isRegularFileKey, .isPackageKey, .isHiddenKey,
        .fileSizeKey, .contentTypeKey, .creationDateKey, .contentModificationDateKey,
    ]

    private static func listFiles(root: URL, progress: (ScanProgress) -> Void) throws -> ScanResult {
        var result = ScanResult()
        var pending = [root]
        while let folder = pending.popLast() {
            try Task.checkCancellation()
            guard let children = try? FileManager.default.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: Array(keys)), !isProject(children, isLooseLocation: MovableFolders.looseLocations(root: root).contains { $0.path == folder.path })
            else {
                result.skippedFolders.append(folder.path)
                continue
            }
            for url in children {
                guard let values = try? url.resourceValues(forKeys: keys) else {
                    result.unreadableFiles += 1
                    continue
                }
                let isFolder = values.isDirectory == true
                guard isFolder || values.isRegularFile == true else { continue }  // symlinks etc.

                // Check junk before hidden: Windows hides files like desktop.ini.
                if isJunk(url.lastPathComponent, isFolder: isFolder) {
                    result.junk.append(item(url, values, isFolder: isFolder))
                } else if values.isHidden == true || url.lastPathComponent.hasPrefix(".") {
                    continue
                } else if values.isPackage == true {
                    result.skippedFolders.append(url.path)
                } else if isFolder {
                    pending.append(url)
                } else if !isCloudOnly(url) {
                    result.files.append(item(url, values, isFolder: false))
                }
            }
            progress(ScanProgress(label: "Found \(result.files.count.formatted()) files…"))
        }
        return result
    }

    private static func item(_ url: URL, _ values: URLResourceValues, isFolder: Bool) -> FileItem {
        FileItem(
            url: url,
            size: isFolder ? folderSize(url) : Int64(values.fileSize ?? 0),
            type: values.contentType?.localizedDescription ?? url.pathExtension.uppercased(),
            created: values.creationDate,
            modified: values.contentModificationDate,
            isFolder: isFolder)
    }

    /// Files in a project only work as a set, even when some are identical, so skip the whole folder.
    private static func isProject(_ children: [URL], isLooseLocation: Bool) -> Bool {
        let names = Set(children.map { $0.lastPathComponent.lowercased() })
        let extensions = Set(children.map { $0.pathExtension.lowercased() })
        if !names.isDisjoint(with: [".git", "node_modules"]) || extensions.contains("xcodeproj") { return true }
        // One stray file like index.html shouldn't rule out everything in the chosen folder or Downloads.
        if isLooseLocation { return false }
        return !names.isDisjoint(with: ["projectsettings", "package.json", "index.html", "project.godot"])  // Unity, web, Godot
            || !extensions.isDisjoint(with: ["sln", "uproject"])  // Visual Studio, Unreal
    }

    static func isJunk(_ fileName: String, isFolder: Bool) -> Bool {
        let name = fileName.lowercased()
        if isFolder { return ["$recycle.bin", "system volume information"].contains(name) }
        return ["thumbs.db", "desktop.ini"].contains(name)
            || name.hasPrefix("~$")
            || ["exe", "msi", "lnk", "url"].contains((name as NSString).pathExtension)
    }

    /// iCloud/OneDrive placeholders: reading one would download it, so leave them alone.
    static func isCloudOnly(_ url: URL) -> Bool {
        var info = stat()
        return lstat(url.path, &info) == 0 && info.st_flags & UInt32(SF_DATALESS) != 0
    }

    static func folderSize(_ url: URL) -> Int64 {
        let files = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey])
        var total: Int64 = 0
        while let file = files?.nextObject() as? URL {
            total += Int64((try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
        }
        return total
    }
}
