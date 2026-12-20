import Foundation

/// Drafts of one document, such as essay_v1, essay_v2 and essay_FINAL. Newest first.
struct VersionGroup: Identifiable, Sendable {
    let name: String  // "essay"
    var files: [FileItem]
    var id: String { files.first?.id ?? name }
}

/// Finds files whose names say they are versions of each other. It goes by names only, so these are never
/// marked Trash automatically.
enum VersionFinder {
    /// What people add to the end of a name. A plain number isn't here, because hw1 and hw2 are different files.
    private static let versionEnding =
        #"[ _.-]*([ _.-](v|ver|version)[ _.-]?\d+(\.\d+)*|[ _.-](final|draft|old|new|revised|rev|edited|updated|latest|copy)[ _.-]?\d*|\(\d+\))$"#

    static func find(among files: [FileItem], duplicates: [DuplicateGroup]) -> [VersionGroup] {
        let extraCopies = Set(DuplicateFolderFinder.extraCopies(in: duplicates).map(\.id))
        let candidates = files.filter { !extraCopies.contains($0.id) && !$0.hasCode && !$0.linksToNearbyFiles }
        let byDocument = Dictionary(grouping: candidates) { file in
            "\(file.url.deletingLastPathComponent().path)/\(documentName(file.url).lowercased()).\(file.url.pathExtension.lowercased())"
        }
        return byDocument.values
            .filter { $0.count > 1 && !DuplicateFinder.isGeneric(named: documentName($0[0].url)) }
            .map { files in
                let newestFirst = files.sorted(by: isNewer)
                return VersionGroup(name: documentName(newestFirst[0].url), files: newestFirst)
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// The name without its version: "essay_FINAL (1)" becomes "essay".
    static func documentName(_ url: URL) -> String {
        var name = url.deletingPathExtension().lastPathComponent
        while let ending = name.range(of: versionEnding, options: [.regularExpression, .caseInsensitive]),
            ending.lowerBound > name.startIndex {
            name.removeSubrange(ending)
        }
        return name
    }

    private static func isNewer(_ first: FileItem, _ second: FileItem) -> Bool {
        let (firstDate, secondDate) = (first.modified ?? .distantPast, second.modified ?? .distantPast)
        if firstDate != secondDate { return firstDate > secondDate }
        return first.url.lastPathComponent.localizedStandardCompare(second.url.lastPathComponent) == .orderedDescending
    }
}
