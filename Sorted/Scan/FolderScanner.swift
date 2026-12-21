import Foundation

/// Read-only: nothing in here changes the disk. Call it off the main thread.
enum FolderScanner {
    static func scan(
        root: URL, installedApps: [String] = InstallerFinder.installedApps(), hashes: FileHashes = FileHashes(),
        progress: @Sendable (ScanProgress) -> Void
    ) throws -> ScanResult {
        var result = try listFiles(root: root, progress: progress)
        result.files.sort { $0.size > $1.size }
        progress(ScanProgress(label: "Looking at folders…"))
        result.folders = try MovableFolders.find(root: root)
        progress(ScanProgress(label: "Comparing folders…"))
        let folders = ComparableFolders.find(in: result, root: root)
        result.duplicateFolders = try DuplicateFolderFinder.find(among: folders, root: root, hashes: hashes, progress: progress)
        let extraFolders = DuplicateFolderFinder.extraCopies(in: result.duplicateFolders).map { $0.id + "/" }
        result.similarFolders = try SimilarFolderFinder.find(among: folders.filter { folder in
            !extraFolders.contains { (folder.folder.id + "/").hasPrefix($0) }
        }, hashes: hashes, progress: progress)
        try DuplicateFinder.findDuplicates(in: &result, root: root, hashes: hashes, progress: progress)
        // Copies that are explained by two similar folders would only be noise one by one.
        result.duplicates.removeAll { group in result.similarFolders.contains { $0.covers(group.files) } }
        result.installers = InstallerFinder.find(among: result.files, apps: installedApps)
        result.versions = VersionFinder.find(among: result.files, duplicates: result.duplicates)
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
                at: folder, includingPropertiesForKeys: Array(keys))
            else {
                result.skippedFolders.append(folder.path)
                continue
            }
            let isLooseLocation = MovableFolders.looseLocations(root: root).contains { $0.path == folder.path }
            if CodeFolders.isCodeFolder(containing: children, isLooseLocation: isLooseLocation) {
                if let values = try? folder.resourceValues(forKeys: keys) {
                    result.codeFolders.append(item(folder, values, isFolder: true, hasCode: true))
                }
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
                if Documents.isOfficeLeftover(url.lastPathComponent, size: values.fileSize ?? 0) {
                    continue
                } else if isJunk(url.lastPathComponent, isFolder: isFolder) {
                    result.junk.append(item(url, values, isFolder: isFolder))
                } else if values.isHidden == true || url.lastPathComponent.hasPrefix(".") {
                    continue
                } else if values.isPackage == true {
                    result.skippedFolders.append(url.path)
                    result.notCompared.append(url)
                } else if isFolder {
                    pending.append(url)
                } else if isCloudOnly(url) {
                    result.notCompared.append(url)
                } else {
                    result.files.append(item(url, values, isFolder: false))
                }
            }
            progress(ScanProgress(label: "Found \(result.files.count.formatted()) files…"))
        }
        return result
    }

    private static func item(_ url: URL, _ values: URLResourceValues, isFolder: Bool, hasCode: Bool = false) -> FileItem {
        FileItem(
            url: url,
            size: isFolder ? folderSize(url) : Int64(values.fileSize ?? 0),
            type: isFolder ? "Folder" : values.contentType?.localizedDescription ?? url.pathExtension.uppercased(),
            created: values.creationDate,
            modified: values.contentModificationDate,
            isFolder: isFolder,
            hasCode: hasCode || (!isFolder && CodeFolders.isCodeFile(url)))
    }

    static func isJunk(_ fileName: String, isFolder: Bool) -> Bool {
        let name = fileName.lowercased()
        if isFolder { return ["$recycle.bin", "system volume information"].contains(name) }
        return ["thumbs.db", "desktop.ini"].contains(name)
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
