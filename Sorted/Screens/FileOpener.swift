import AppKit

/// Opens a file the way Finder does: in whichever app the person uses for that type.
enum FileOpener {
    static func open(_ url: URL) {
        // If no app can open it, show where it is instead.
        if !NSWorkspace.shared.open(url) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
    }
}
