import Foundation

/// Code breaks easily: files refer to each other by name and place. So code files are never renamed,
/// and a folder of code is only ever treated as one thing.
enum CodeFolders {
    private static let codeExtensions: Set<String> = [
        "c", "h", "cc", "cpp", "hpp", "cs", "java", "kt", "scala", "swift", "m", "go", "rs", "rb", "php", "py", "ipynb", "r",
        "js", "jsx", "ts", "tsx", "css", "scss", "html", "vue", "sql", "sh",
    ]
    private static let repositoryNames: Set<String> = [".git", "node_modules"]
    private static let projectNames: Set<String> = [
        "makefile", "cmakelists.txt", "requirements.txt", "pyproject.toml", "cargo.toml", "go.mod", "readme.md",
        "package.json", "index.html", "projectsettings", "project.godot",  // the last two are Unity and Godot
    ]
    private static let projectExtensions: Set<String> = ["sln", "uproject"]  // Visual Studio, Unreal

    static func isCodeFile(_ url: URL) -> Bool { codeExtensions.contains(url.pathExtension.lowercased()) }

    /// One stray code file shouldn't rule out everything in Downloads, so loose locations need stronger proof.
    static func isCodeFolder(containing children: [URL], isLooseLocation: Bool) -> Bool {
        let names = Set(children.map { $0.lastPathComponent.lowercased() })
        let extensions = Set(children.map { $0.pathExtension.lowercased() })
        if !names.isDisjoint(with: repositoryNames) || extensions.contains("xcodeproj") { return true }
        if isLooseLocation { return false }
        if !names.isDisjoint(with: projectNames) || !extensions.isDisjoint(with: projectExtensions) { return true }
        let visible = children.filter { !$0.lastPathComponent.hasPrefix(".") && !$0.hasDirectoryPath }
        return !visible.isEmpty && visible.filter(isCodeFile).count * 2 >= visible.count
    }
}
