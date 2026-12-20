import Foundation

/// Moves files to the Trash or into folders. Every step is written to the journal so it can be undone.
enum FileMover {
    private static let fm = FileManager.default

    /// Moves files to the Trash. `keepers` maps each duplicate to the copy that has to survive it.
    static func trash(_ items: [FileItem], keepers: [FileItem.ID: FileItem], root: URL) throws -> Outcome {
        var outcome = Outcome()
        let log = try Journal.startFile(root: root)
        defer { try? log.close() }

        for item in items {
            let name = item.url.lastPathComponent
            guard isInside(item.url, root), isUnchanged(item) else {
                outcome.problems.append("\(name): changed since the scan, left alone")
                continue
            }
            if let keeper = keepers[item.id], !isUnchanged(keeper) || !isStillCopy(item, of: keeper) {
                outcome.problems.append("\(name): the copy to keep is missing or changed, left alone")
                continue
            }
            var trashed: NSURL?
            do {
                try fm.trashItem(at: item.url, resultingItemURL: &trashed)
            } catch {
                outcome.problems.append("\(name): \(error.localizedDescription)")
                continue
            }
            outcome.done.insert(item.id)
            guard let trashed = trashed as URL? else {
                outcome.problems.append("\(name): in the Trash, but only Finder's Put Back can restore it")
                continue
            }
            let entry = JournalEntry(
                action: .trash, from: item.url.path, to: trashed.path,
                bookmark: try? trashed.bookmarkData(options: .withSecurityScope))
            do {
                try log.write(contentsOf: Journal.line(entry))
            } catch {
                // Without a record there is no undo, so put it back and stop.
                try? fm.moveItem(at: trashed, to: item.url)
                if fm.fileExists(atPath: item.url.path) { outcome.done.remove(item.id) }
                outcome.problems.append("Stopped: couldn't write the undo journal. \(error.localizedDescription)")
                break
            }
        }
        return outcome
    }

    /// Moves files into folders under `root`, making the folders as needed. Never overwrites anything.
    static func move(_ moves: [(item: FileItem, to: URL)], root: URL) throws -> Outcome {
        var outcome = Outcome()
        let log = try Journal.startFile(root: root)
        defer { try? log.close() }

        for (item, target) in moves {
            let name = item.url.lastPathComponent
            guard isInside(item.url, root), isUnchanged(item) else {
                outcome.problems.append("\(name): changed since the scan, left alone")
                continue
            }
            let final: URL
            do {
                guard target.path.hasPrefix(root.path + "/"), !target.pathComponents.contains("..") else {
                    throw SortedError("that folder is outside the one you chose")
                }
                try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                // Checked again now that the folder exists, in case part of the path is a link to somewhere else.
                guard isInside(target, root) else { throw SortedError("that folder is outside the one you chose") }
                final = available(target)
                try fm.moveItem(at: item.url, to: final)
            } catch {
                outcome.problems.append("\(name): \(error.localizedDescription)")
                continue
            }
            do {
                try log.write(contentsOf: Journal.line(JournalEntry(action: .move, from: item.url.path, to: final.path)))
                outcome.done.insert(item.id)
            } catch {
                try? fm.moveItem(at: final, to: item.url)
                outcome.problems.append("Stopped: couldn't write the undo journal. \(error.localizedDescription)")
                break
            }
        }
        return outcome
    }

    /// A folder may have gained or lost files since the scan, so compare the two again.
    private static func isStillCopy(_ item: FileItem, of keeper: FileItem) -> Bool {
        guard item.isFolder else { return true }
        guard let listing = FolderContents.listing(of: item.url) else { return false }
        return listing == FolderContents.listing(of: keeper.url)
    }

    private static func isInside(_ url: URL, _ root: URL) -> Bool {
        guard let parent = realPath(url.deletingLastPathComponent()), let root = realPath(root) else { return false }
        return parent == root || parent.hasPrefix(root + "/")
    }

    /// The path with every link followed. Nil if it doesn't exist.
    private static func realPath(_ url: URL) -> String? {
        guard let path = realpath(url.path, nil) else { return nil }
        defer { free(path) }
        return String(cString: path)
    }

    private static func isUnchanged(_ item: FileItem) -> Bool {
        if item.isFolder { return fm.fileExists(atPath: item.url.path) }
        // A fresh URL, because URLs cache their resource values.
        let values = try? URL(fileURLWithPath: item.url.path)
            .resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        return values?.fileSize.map(Int64.init) == item.size && values?.contentModificationDate == item.modified
    }

    /// "Report.pdf" → "Report 2.pdf" if the name is taken.
    static func available(_ url: URL) -> URL {
        let base = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension.isEmpty ? "" : "." + url.pathExtension
        var candidate = url
        var number = 2
        while fm.fileExists(atPath: candidate.path) {
            candidate = url.deletingLastPathComponent().appending(path: "\(base) \(number)\(ext)")
            number += 1
        }
        return candidate
    }
}
