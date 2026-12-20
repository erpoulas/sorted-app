import Foundation

struct JournalEntry: Codable, Sendable {
    enum Action: String, Codable { case trash, move }
    let action: Action
    let from: String
    let to: String
    /// Lets the sandboxed app reach the item in the Trash again after a relaunch.
    var bookmark: Data?
}

/// One earlier Apply, with its files grouped by folder for the Restore window.
struct PastApply: Identifiable, Sendable {
    struct File: Identifiable, Sendable {
        let id: String  // where the file is now
        let path: String
    }
    struct Group: Identifiable, Sendable {
        let name: String  // empty for loose files
        let files: [File]
        var id: String { name }
    }
    let file: URL
    let date: Date
    let groups: [Group]
    var id: URL { file }
}

struct Outcome: Sendable {
    var done: Set<String> = []  // original paths
    var problems: [String] = []
}

struct SortedError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}
