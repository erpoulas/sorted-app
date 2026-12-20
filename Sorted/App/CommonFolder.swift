import Foundation

/// The places where files usually pile up, offered as shortcuts on the first step.
enum CommonFolder: String, CaseIterable, Identifiable {
    case downloads = "Downloads", desktop = "Desktop", documents = "Documents"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .downloads: "arrow.down.circle"
        case .desktop: "menubar.dock.rectangle"
        case .documents: "doc"
        }
    }

    /// In the real home folder. The sandbox reports its own private one instead.
    var url: URL {
        let home = getpwuid(getuid()).flatMap { String(validatingCString: $0.pointee.pw_dir) } ?? NSHomeDirectory()
        return URL(fileURLWithPath: home).appending(path: rawValue)
    }
}
