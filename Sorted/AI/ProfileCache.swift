import Foundation

/// Finished profiles, so a second run only looks at new or changed files.
struct ProfileCache {
    private static let file = URL.applicationSupportDirectory.appending(path: "Sorted/profiles.json")
    private var profiles: [String: FileProfile]

    init() {
        profiles = (try? JSONDecoder().decode([String: FileProfile].self, from: Data(contentsOf: Self.file))) ?? [:]
    }

    subscript(file: FileItem) -> FileProfile? {
        get { profiles[key(file)] }
        set { profiles[key(file)] = newValue }
    }

    func save() {
        try? FileManager.default.createDirectory(at: Self.file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(profiles).write(to: Self.file, options: .atomic)
    }

    static func clear() { try? FileManager.default.removeItem(at: file) }

    private func key(_ file: FileItem) -> String {
        // The suffix makes types the app has since learned to read get read again.
        let suffix = ["pptx", "xlsx", "zip"].contains(file.url.pathExtension.lowercased()) ? "|2" : ""
        return "\(file.id)|\(file.modified?.timeIntervalSince1970 ?? 0)\(suffix)"
    }
}
