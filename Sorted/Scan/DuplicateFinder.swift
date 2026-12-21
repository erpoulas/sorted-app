import CryptoKit
import Foundation

/// Finds files with identical contents and picks which copy to keep.
enum DuplicateFinder {
    static func findDuplicates(
        in result: inout ScanResult, root: URL, hashes: FileHashes, progress: (ScanProgress) -> Void
    ) throws {
        // Files inside a copied folder go or stay with that folder, so they aren't listed one by one.
        let copiedFolders = DuplicateFolderFinder.extraCopies(in: result.duplicateFolders).map { $0.id + "/" }
        let candidates = result.files.filter { file in
            file.size > 0 && !copiedFolders.contains { file.id.hasPrefix($0) }
        }
        // Only files sharing a size can be identical, so only those get hashed.
        let sameSize = Dictionary(grouping: candidates, by: \.size)
            .values.filter { $0.count > 1 }.flatMap { $0 }
        let totalBytes = max(1, sameSize.reduce(0) { $0 + $1.size })
        var doneBytes: Int64 = 0
        var byHash: [String: [FileItem]] = [:]

        for file in sameSize {
            progress(ScanProgress(
                label: "Comparing \(file.url.lastPathComponent)",
                fraction: Double(doneBytes) / Double(totalBytes)))
            do {
                byHash[try hashes.hash(of: file.url), default: []].append(file)
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                result.unreadableFiles += 1
            }
            doneBytes += file.size
        }

        result.duplicates = byHash.filter { $0.value.count > 1 }
            .map { group(id: $0, $1, root: root) }
            .sorted { $0.files[0].size * Int64($0.files.count - 1) > $1.files[0].size * Int64($1.files.count - 1) }
    }

    /// Puts the copy to keep first. Works for files and for whole folders.
    static func group(id: String, _ copies: [FileItem], root: URL) -> DuplicateGroup {
        let ranked = copies.sorted { keeperRank($0.url, root: root) < keeperRank($1.url, root: root) }
        return DuplicateGroup(
            id: id, files: ranked, keeper: ranked[0].id,
            keeperReason: reason(toKeep: ranked[0].url, over: ranked.dropFirst().map(\.url), root: root))
    }

    static func sha256(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while try autoreleasepool(invoking: {
            try Task.checkCancellation()
            guard let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty else { return false }
            hasher.update(data: chunk)
            return true
        }) {}
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// Says which of the rules in `keeperRank` decided it, in plain words.
    private static func reason(toKeep keeper: URL, over others: [URL], root: URL) -> String {
        if !isPartial(keeper), others.allSatisfy(isPartial) { return "The others are unfinished downloads" }
        if !isInDownloads(keeper, root: root), others.allSatisfy({ isInDownloads($0, root: root) }) {
            return "Already filed outside Downloads"
        }
        if !isGeneric(keeper) && others.allSatisfy(isGeneric) || !isNamedAsCopy(keeper) && others.allSatisfy(isNamedAsCopy) { return "Has the original name" }
        return "Easiest one to find"
    }

    private static func isPartial(_ url: URL) -> Bool {
        ["part", "crdownload", "download", "tmp"].contains(url.pathExtension.lowercased())
    }

    private static func isInDownloads(_ url: URL, root: URL) -> Bool {
        url.path.dropFirst(root.path.count).lowercased().split(separator: "/").dropLast().contains("downloads")
    }

    /// Lowest rank is kept: not an unfinished download, then outside Downloads, then a meaningful name, then the shortest path.
    static func keeperRank(_ url: URL, root: URL) -> (Int, Int, String) {
        let relative = url.path.dropFirst(root.path.count)
        let penalty = (isPartial(url) ? 4 : 0) + (isInDownloads(url, root: root) ? 2 : 0) + (isGeneric(url) ? 1 : 0)
        return (penalty, relative.count, url.path)
    }

    private static func isGeneric(_ url: URL) -> Bool { isNamedAsCopy(url) || isGeneric(named: stem(url)) }

    /// A name that says nothing about the file, like "download" or "IMG_2093".
    static func isGeneric(named name: String) -> Bool {
        matches(name, [
            #"^(untitled|unnamed|new|document|doc|image|img|dsc|scan|download|file|temp|tmp)[ _-]?\d*$"#,
            #"^[\d _-]+$"#,
        ])
    }

    private static func isNamedAsCopy(_ url: URL) -> Bool {
        matches(stem(url), [
            #"(^|[ _-])copy( ?\(?\d+\)?)?$"#,  // "Report - Copy (2)"
            #"\(\d+\)$"#,  // "Report (1)"
        ])
    }

    private static func stem(_ url: URL) -> String { url.deletingPathExtension().lastPathComponent }

    private static func matches(_ name: String, _ patterns: [String]) -> Bool {
        patterns.contains { name.range(of: $0, options: [.regularExpression, .caseInsensitive]) != nil }
    }
}
