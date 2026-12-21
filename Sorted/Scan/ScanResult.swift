import Foundation

struct FileItem: Identifiable, Hashable, Sendable {
    let url: URL
    let size: Int64
    let type: String
    let created: Date?
    let modified: Date?
    var isFolder = false
    var isMostlyImages = false  // folders only
    var hasCode = false  // a code file, or a folder with code in it

    var id: String { url.path }

    /// Project files that point to pictures, video or sound saved beside them. Moving one breaks its links.
    var linksToNearbyFiles: Bool { Self.isLinkedProject(url) }

    static func isLinkedProject(_ url: URL) -> Bool {
        url.pathExtension.range(
            of: #"^(blend\d*|prproj|aep|indd)$"#,  // Blender and its backups, Premiere, After Effects, InDesign
            options: [.regularExpression, .caseInsensitive]) != nil
    }
}

struct DuplicateGroup: Identifiable, Sendable {
    let id: String  // SHA-256 of the contents
    var files: [FileItem]
    var keeper: FileItem.ID
    var keeperReason = ""  // why that copy was picked
}

struct ScanResult: Sendable {
    var files: [FileItem] = []  // everything except junk, largest first
    var duplicates: [DuplicateGroup] = []
    var duplicateFolders: [DuplicateGroup] = []
    var similarFolders: [SimilarFolderGroup] = []
    var installers: [Installer] = []
    var versions: [VersionGroup] = []
    var codeFolders: [FileItem] = []  // left as they are inside
    var junk: [FileItem] = []
    var folders: [FileItem] = []  // safe to move as one piece
    var skippedFolders: [String] = []  // packages and unreadable folders
    var notCompared: [URL] = []  // app packages, and files that are only in iCloud
    var unreadableFiles = 0
}

struct ScanProgress: Sendable {
    var label: String
    var fraction: Double?
}

extension ScanProgress {
    /// "Comparing folders, 120 of 800", with the bar filled that far.
    static func counting(_ label: String, _ done: Int, of total: Int) -> ScanProgress {
        ScanProgress(label: "\(label), \(done) of \(total)", fraction: Double(done) / Double(max(1, total)))
    }
}
