import Foundation

/// Makes the AI's folder and file names safe to use on disk.
enum FolderNames {
    static let unsorted = "Unsorted"

    /// At most two levels, and never anything that could lead outside the Sorted folder.
    static func cleanPath(_ parts: [String?]) -> String {
        let parts = parts.compactMap { $0 }.map(cleanName).filter { !$0.isEmpty && !["none", "nil", "null", "n/a"].contains($0.lowercased()) }
        return parts.isEmpty ? unsorted : parts.prefix(2).joined(separator: "/")
    }

    static func cleanName(_ name: String) -> String {
        let safe = name.components(separatedBy: CharacterSet(charactersIn: "/:\\").union(.controlCharacters)).joined(separator: " ")
        return String(safe.prefix(80)).trimmingCharacters(in: CharacterSet(charactersIn: ". ").union(.whitespaces))
    }
}
