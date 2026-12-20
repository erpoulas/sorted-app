import Foundation
import UniformTypeIdentifiers

/// One file or folder in the plan: where it will go and what it will be called.
struct SortItem: Identifiable {
    let file: FileItem
    let profile: FileProfile?  // nil if the AI couldn't read it
    var destination: String  // "School/BIOL 1100 Intro to Biology"
    var isIncluded = true

    /// The AI's clearer name, without the extension. Nil if it had nothing better to offer.
    let suggestedName: String?
    /// Starts as the suggestion, and can be edited.
    var newName: String
    var usesNewName = false

    init(file: FileItem, profile: FileProfile?, destination: String) {
        self.file = file
        self.profile = profile
        self.destination = destination
        // Renaming code can break the files that refer to it.
        suggestedName = file.hasCode ? nil : profile.flatMap { Self.suggestion($0.suggestedName, for: file) }
        newName = suggestedName ?? ""
    }

    var id: FileItem.ID { file.id }
    var currentName: String { file.url.lastPathComponent }
    var isImage: Bool { file.isFolder ? file.isMostlyImages : UTType(filenameExtension: file.url.pathExtension)?.conforms(to: .image) == true }

    /// ".pdf", or nothing for folders. Renaming never changes it.
    var fileExtension: String {
        file.isFolder || file.url.pathExtension.isEmpty ? "" : "." + file.url.pathExtension
    }

    var finalName: String {
        guard usesNewName else { return currentName }
        let name = FolderNames.cleanName(Self.removing(fileExtension, from: newName))
        return name.isEmpty ? currentName : name + fileExtension
    }

    private static func suggestion(_ name: String, for file: FileItem) -> String? {
        let fileExtension = file.isFolder ? "" : "." + file.url.pathExtension
        let name = FolderNames.cleanName(removing(fileExtension, from: name))
        let current = removing(fileExtension, from: file.url.lastPathComponent)
        return name.isEmpty || isSameWords(name, current) ? nil : name
    }

    private static func removing(_ fileExtension: String, from name: String) -> String {
        guard fileExtension.count > 1, name.lowercased().hasSuffix(fileExtension.lowercased()) else { return name }
        return String(name.dropLast(fileExtension.count))
    }

    /// "boarding-pass" and "Boarding Pass" aren't different enough to bother anyone about.
    private static func isSameWords(_ first: String, _ second: String) -> Bool {
        func letters(_ name: String) -> String { name.lowercased().filter { $0.isLetter || $0.isNumber } }
        return letters(first) == letters(second)
    }
}
