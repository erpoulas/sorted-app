import CryptoKit
import Foundation

/// Everything inside a folder, so that two folders can be compared. Hidden files count too, because
/// a copy with its own unsaved Git history isn't really a copy.
enum FolderContents {
    /// Each file's place in the folder and its size. Nil if any of it can't be read.
    static func listing(of folder: URL) -> [String: Int]? {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]
        var couldReadAll = true
        guard let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: Array(keys), errorHandler: { _, _ in
            couldReadAll = false
            return true
        }) else { return nil }
        var listing: [String: Int] = [:]
        while let file = files.nextObject() as? URL {
            guard let values = try? file.resourceValues(forKeys: keys) else { return nil }
            if file.lastPathComponent == ".DS_Store" { continue }  // only Finder's window settings
            if values.isSymbolicLink == true { return nil }  // too easy to get wrong, so don't compare it
            if FolderScanner.isCloudOnly(file) { return nil }
            if values.isRegularFile == true { listing[String(file.path.dropFirst(folder.path.count + 1))] = values.fileSize ?? 0 }
        }
        return couldReadAll ? listing : nil
    }

    /// One code that is the same for two folders only if every file inside them is the same.
    static func sha256(of folder: URL, listing: [String: Int], hashes: FileHashes) throws -> String {
        var hasher = SHA256()
        for path in listing.keys.sorted() {
            hasher.update(data: Data("\(path)\0".utf8))
            hasher.update(data: Data(try hashes.hash(of: folder.appending(path: path)).utf8))
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
