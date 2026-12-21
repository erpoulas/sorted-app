import Foundation

/// Remembers each file's fingerprint during one scan. Copied folders, similar folders and copied files
/// all need fingerprints, often of the same files, and reading a big file from the disk is the slow part.
final class FileHashes {
    private let read: (URL) throws -> String
    private var known: [String: String] = [:]  // by path

    /// `read` is only replaced in tests, to count how often each file is read.
    init(read: @escaping (URL) throws -> String = DuplicateFinder.sha256) {
        self.read = read
    }

    /// A code that is the same for two files only if everything in them is the same.
    func hash(of url: URL) throws -> String {
        if let hash = known[url.path] { return hash }
        // A file that couldn't be read isn't remembered, so the next step tries again and finds out for itself.
        let hash = try read(url)
        known[url.path] = hash
        return hash
    }
}
