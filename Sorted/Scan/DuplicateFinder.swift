import CryptoKit
import Foundation

/// Finds files with identical contents and picks which copy to keep.
enum DuplicateFinder {
    static func findDuplicates(
        in result: inout ScanResult, root: URL, progress: (ScanProgress) -> Void
    ) throws {
        // Only files sharing a size can be identical, so only those get hashed.
        let sameSize = Dictionary(grouping: result.files.filter { $0.size > 0 }, by: \.size)
            .values.filter { $0.count > 1 }.flatMap { $0 }
        let totalBytes = max(1, sameSize.reduce(0) { $0 + $1.size })
        var doneBytes: Int64 = 0
        var byHash: [String: [FileItem]] = [:]

        for file in sameSize {
            progress(ScanProgress(
                label: "Comparing \(file.url.lastPathComponent)",
                fraction: Double(doneBytes) / Double(totalBytes)))
            do {
                byHash[try sha256(of: file.url), default: []].append(file)
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                result.unreadableFiles += 1
            }
            doneBytes += file.size
        }

        result.duplicates = byHash.filter { $0.value.count > 1 }
            .map { hash, files in
                let ranked = files.sorted { keeperRank($0.url, root: root) < keeperRank($1.url, root: root) }
                return DuplicateGroup(id: hash, files: ranked, keeper: ranked[0].id)
            }
            .sorted { $0.files[0].size * Int64($0.files.count - 1) > $1.files[0].size * Int64($1.files.count - 1) }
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

    /// Lowest rank is kept: not an unfinished download, then outside Downloads, then a meaningful name, then the shortest path.
    static func keeperRank(_ url: URL, root: URL) -> (Int, Int, String) {
        let relative = url.path.dropFirst(root.path.count)
        let folders = relative.lowercased().split(separator: "/").dropLast()
        let isPartial = ["part", "crdownload", "download", "tmp"].contains(url.pathExtension.lowercased())
        let penalty = (isPartial ? 4 : 0) + (folders.contains("downloads") ? 2 : 0) + (isGeneric(url) ? 1 : 0)
        return (penalty, relative.count, url.path)
    }

    private static func isGeneric(_ url: URL) -> Bool {
        let name = url.deletingPathExtension().lastPathComponent
        let patterns = [
            #"(^|[ _-])copy( ?\(?\d+\)?)?$"#,  // "Report - Copy (2)"
            #"\(\d+\)$"#,  // "Report (1)"
            #"^(untitled|unnamed|new|document|doc|image|img|dsc|scan|download|file|temp|tmp)[ _-]?\d*$"#,
            #"^[\d _-]+$"#,
        ]
        return patterns.contains { name.range(of: $0, options: [.regularExpression, .caseInsensitive]) != nil }
    }
}
