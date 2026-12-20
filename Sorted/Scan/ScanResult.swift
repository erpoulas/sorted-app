import Foundation

struct FileItem: Identifiable, Hashable, Sendable {
    let url: URL
    let size: Int64
    let type: String
    let created: Date?
    let modified: Date?
    var isFolder = false
    var isMostlyImages = false  // folders only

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
    var junk: [FileItem] = []
    var folders: [FileItem] = []  // safe to move as one piece
    var skippedFolders: [String] = []  // projects, packages and unreadable folders
    var unreadableFiles = 0
}

struct ScanProgress: Sendable {
    var label: String
    var fraction: Double?
}
