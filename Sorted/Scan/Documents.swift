import Foundation

/// Documents are often someone's own work, so Sorted never marks one Trash by itself.
enum Documents {
    private static let extensions: Set<String> = [
        "doc", "docx", "rtf", "odt", "pages", "pdf", "ppt", "pptx", "key", "xls", "xlsx", "numbers",
    ]

    static func isDocument(_ url: URL) -> Bool { extensions.contains(url.pathExtension.lowercased()) }

    /// True for a document, or a folder with one anywhere inside.
    static func isPart(of item: FileItem) -> Bool {
        guard item.isFolder else { return isDocument(item.url) }
        let contents = FileManager.default.enumerator(at: item.url, includingPropertiesForKeys: nil)
        while let url = contents?.nextObject() as? URL {
            if isDocument(url) { return true }
        }
        return false
    }

    /// The tiny file Office leaves beside a document that is open: "~$essay.docx". It looks like a real document,
    /// so listing it would only scare people.
    static func isOfficeLeftover(_ name: String, size: Int) -> Bool { name.hasPrefix("~$") && size < 1000 }
}
