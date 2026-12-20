import Foundation

/// Puts files back where they came from, using the journal.
enum FileRestorer {
    private static let fm = FileManager.default

    static var canUndo: Bool { Journal.latestFile() != nil }

    /// Reverses the most recent Apply.
    static func undoLast() throws -> Outcome {
        guard let file = Journal.latestFile() else { throw SortedError("There is nothing to undo.") }
        return try undo(file)
    }

    /// Reverses the actions in one journal file, or only those whose `to` path is in `chosen`.
    /// Anything not chosen, or that fails, stays in the journal so it can be restored later.
    static func undo(_ file: URL, only chosen: Set<String>? = nil) throws -> Outcome {
        let (header, entries) = try Journal.read(file)
        let root = header.bookmark.flatMap(Journal.resolve)
        let hasAccess = root?.startAccessingSecurityScopedResource() ?? false
        defer { if hasAccess { root?.stopAccessingSecurityScopedResource() } }
        guard fm.isWritableFile(atPath: header.root) else {
            throw SortedError("Sorted can't reach \(header.root). Choose that folder, then try again.")
        }

        var outcome = Outcome()
        var remaining: [JournalEntry] = []
        for entry in entries.reversed() {
            guard chosen?.contains(entry.to) ?? true else {
                remaining.append(entry)
                continue
            }
            do {
                try restore(entry)
                outcome.done.insert(entry.from)
                if entry.action == .move { removeEmptyFolders(above: entry.to, root: header.root) }
            } catch {
                remaining.append(entry)
                let name = (entry.from as NSString).lastPathComponent
                outcome.problems.append("\(name): \(error.localizedDescription)")
            }
        }

        if outcome.done.isEmpty { return outcome }  // keep the journal as it is
        if !remaining.isEmpty {
            var data = try Journal.line(header)
            for entry in remaining.reversed() { data += try Journal.line(entry) }
            let name = file.deletingPathExtension().lastPathComponent + "-rest.jsonl"
            try data.write(to: file.deletingLastPathComponent().appending(path: name))
        }
        try fm.moveItem(at: file, to: file.appendingPathExtension("undone"))
        return outcome
    }

    /// Everything that can still be put back, newest Apply first.
    static func history() throws -> [PastApply] {
        try Journal.journalFiles().compactMap { file -> PastApply? in
            let entries = try Journal.read(file).1
            guard let first = entries.first else { return nil }
            // Group by the first folder below the deepest one that all the files share.
            var shared = folders(of: first.from)
            for entry in entries { shared = zip(shared, folders(of: entry.from)).prefix { $0 == $1 }.map(\.0) }
            let groups = Dictionary(grouping: entries) { entry in
                folders(of: entry.from).dropFirst(shared.count).first ?? ""
            }
            let seconds = Double(file.lastPathComponent.prefix(14)) ?? 0
            return PastApply(
                file: file, date: Date(timeIntervalSince1970: seconds),
                groups: groups.map { name, entries in
                    PastApply.Group(name: String(name), files: entries.map {
                        .init(id: $0.to, path: $0.from.split(separator: "/").dropFirst(shared.count).joined(separator: "/"))
                    }.sorted { $0.path < $1.path })
                }.sorted { $0.files.count > $1.files.count })
        }
    }

    private static func folders(of path: String) -> [Substring] { path.split(separator: "/").dropLast() }

    private static func restore(_ entry: JournalEntry) throws {
        let bookmarked = entry.bookmark.flatMap(Journal.resolve)
        let hasAccess = bookmarked?.startAccessingSecurityScopedResource() ?? false
        defer { if hasAccess { bookmarked?.stopAccessingSecurityScopedResource() } }

        let original = URL(fileURLWithPath: entry.from)
        try fm.createDirectory(at: original.deletingLastPathComponent(), withIntermediateDirectories: true)
        try fm.moveItem(at: URL(fileURLWithPath: entry.to), to: FileMover.available(original))
    }

    /// Tidies up folders that sorting made. rmdir refuses to remove a folder with anything in it.
    private static func removeEmptyFolders(above path: String, root: String) {
        var folder = (path as NSString).deletingLastPathComponent
        while folder.hasPrefix(root + "/"), rmdir(folder) == 0 {
            folder = (folder as NSString).deletingLastPathComponent
        }
    }
}
