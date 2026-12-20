import Foundation

/// Makes the AI's folder and file names safe to use on disk.
enum FolderNames {
    static let unsorted = "Unsorted"

    /// At most two levels, and never anything that could lead outside the Sorted folder.
    static func cleanPath(_ parts: [String?]) -> String {
        let names = parts.compactMap { $0 }.filter { !isNoAnswer($0) }.map(cleanName).filter { !$0.isEmpty }
        guard let folder = names.first else { return unsorted }
        guard names.count > 1, names[1].lowercased() != folder.lowercased() else { return folder }
        return "\(folder)/\(names[1])"
    }

    /// The model sometimes writes one of these instead of leaving an answer out.
    private static func isNoAnswer(_ answer: String) -> Bool {
        ["none", "nil", "null", "n/a"].contains(answer.lowercased())
    }

    static func cleanName(_ name: String) -> String {
        let safe = name.components(separatedBy: CharacterSet(charactersIn: "/:\\").union(.controlCharacters)).joined(separator: " ")
        return String(safe.prefix(80)).trimmingCharacters(in: CharacterSet(charactersIn: ". ").union(.whitespaces))
    }
}
