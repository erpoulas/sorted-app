import Foundation

/// A made-up messy folder that comes with the app, for trying it out before trusting it with real files.
enum PracticeFolder {
    private static let home = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appending(path: "Practice")

    /// A new copy every time, so practising always starts with the whole mess. macOS clears old ones away.
    static func makeFresh() throws -> URL {
        guard let original = Bundle.main.url(forResource: "SampleMess", withExtension: nil) else {
            throw SortedError("The practice files are missing from the app.")
        }
        let parent = home.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        let copy = parent.appending(path: "Practice Mess")
        try FileManager.default.copyItem(at: original, to: copy)
        return copy
    }

    static func contains(_ folder: URL) -> Bool { folder.path.hasPrefix(home.path + "/") }
}
