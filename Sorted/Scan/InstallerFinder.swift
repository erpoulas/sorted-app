import Foundation

/// A .dmg or .pkg file. Once its app is installed, it only takes up space.
struct Installer: Identifiable, Sendable {
    let file: FileItem
    let isInstalled: Bool
    var id: FileItem.ID { file.id }
}

enum InstallerFinder {
    /// Words that installers add after the app's name.
    private static let extraWords: Set<String> = [
        "mac", "macos", "osx", "darwin", "arm64", "aarch64", "x64", "x86", "amd64", "intel", "apple", "silicon", "universal",
        "installer", "install", "setup", "desktop", "latest", "stable", "release", "copy",
    ]

    static func find(among files: [FileItem], apps: [String]) -> [Installer] {
        files.filter { ["dmg", "pkg"].contains($0.url.pathExtension.lowercased()) }
            .map { Installer(file: $0, isInstalled: isInstalled($0.url, apps: apps)) }
    }

    /// The names of the apps in the Applications folder.
    static func installedApps() -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: "/Applications")) ?? [])
            .filter { $0.hasSuffix(".app") }.map { String($0.dropLast(4)) }
    }

    /// True if the name is an app's name followed only by versions and words like "arm64".
    /// "Code Runner" must not match an app called "Code".
    static func isInstalled(_ installer: URL, apps: [String]) -> Bool {
        var name = words(in: installer.deletingPathExtension().lastPathComponent)
        while let last = name.last, extraWords.contains(last) || isVersion(last) { name.removeLast() }
        return !name.isEmpty && apps.contains { words(in: $0).joined() == name.joined() }
    }

    private static func words(in name: String) -> [String] {
        name.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    /// "131", "v2" or "x86"-style leftovers such as the 64 in "x86_64".
    private static func isVersion(_ word: String) -> Bool {
        word.range(of: #"^v?\d+$"#, options: .regularExpression) != nil
    }
}
