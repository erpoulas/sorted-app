import FoundationModels

/// The folder structure, as the AI writes it.
@Generable
struct FolderPlan {
    @Generable
    struct Entry {
        @Guide(description: "The line number from the list")
        var number: Int
        @Guide(description: "Top-level folder name")
        var folder: String
        @Guide(description: "Folder inside it, only if it's useful")
        var subfolder: String?
    }
    @Guide(description: "One entry for every line in the list")
    var entries: [Entry]
}

/// Turns the topics of all the files into a small set of tidy folders.
enum FolderPlanner {
    struct Topic: Hashable {
        let category: String
        let subcategory: String?
    }

    /// Where each file goes, as "Folder" or "Folder/Subfolder".
    static func destinations(for profiles: [FileItem.ID: FileProfile]) async throws -> [FileItem.ID: String] {
        let sure = profiles.filter { $0.value.confidence >= 0.6 }
        let topics = sure.mapValues { Topic(category: $0.category, subcategory: $0.subcategory) }
        // Classes are already named consistently, so only the rest needs tidying by the model.
        let others = Set(topics.values).filter { $0.category.lowercased() != "school" }
        let counts = Dictionary(topics.values.map { ($0, 1) }, uniquingKeysWith: +)
        let folders = try await plan(others.sorted { counts[$0, default: 0] > counts[$1, default: 0] }, counts)

        return profiles.mapValues { _ in FolderNames.unsorted }.merging(topics.mapValues { topic in
            folders[topic] ?? FolderNames.cleanPath([topic.category, topic.subcategory])
        }) { $1 }
    }

    private static func plan(_ topics: [Topic], _ counts: [Topic: Int]) async throws -> [Topic: String] {
        let topics = Array(topics.prefix(80))  // rarer ones keep the names they already have
        guard !topics.isEmpty else { return [:] }
        let list = topics.enumerated().map { index, topic in
            "\(index + 1). \(topic.category) / \(topic.subcategory ?? "-") (\(counts[topic, default: 0]) files)"
        }.joined(separator: "\n")
        let session = LanguageModelSession(instructions: """
            You design a small, tidy folder structure. Give every numbered line a folder and, if useful, a subfolder. \
            Merge lines that mean nearly the same thing by giving them identical names. Use at most 10 top-level \
            folders, with short names in Title Case. Don't make a subfolder for just one or two files.
            """)
        do {
            let plan = try await session.respond(to: list, generating: FolderPlan.self, options: GenerationOptions(sampling: .greedy)).content
            var result: [Topic: String] = [:]
            for entry in plan.entries where topics.indices.contains(entry.number - 1) {
                result[topics[entry.number - 1]] = FolderNames.cleanPath([entry.folder, entry.subfolder])
            }
            return result
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            return [:]  // the categories work as folder names without the tidy-up
        }
    }
}
