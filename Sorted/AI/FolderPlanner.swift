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
    /// Folders that are already there come first, and only what doesn't fit in them gets new ones.
    static func destinations(
        for profiles: [FileItem.ID: FileProfile], existingFolders: [ExistingFolder] = []
    ) async throws -> [FileItem.ID: String] {
        let sure = profiles.filter { $0.value.confidence >= 0.6 }
        let topics = sure.mapValues { Topic(category: $0.category, subcategory: $0.subcategory) }
        // Classes are already named consistently, so only the rest needs tidying by the model.
        let others = Set(topics.values).filter { $0.category.lowercased() != "school" }
        let counts = Dictionary(topics.values.map { ($0, 1) }, uniquingKeysWith: +)
        var folders = classFolders(for: Set(topics.values), among: existingFolders)
        for topic in others where !existingFolders.isEmpty {
            let example = sure.first { topics[$0.key] == topic }?.value.summary ?? ""
            let words = [topic.category, topic.subcategory].compactMap { $0 }.joined(separator: " / ")
            folders[topic] = try await FolderMatcher.folder(for: words, example: example, among: existingFolders)?.name
        }
        let homeless = others.filter { folders[$0] == nil }
        folders.merge(try await plan(homeless.sorted { counts[$0, default: 0] > counts[$1, default: 0] }, counts)) { known, _ in known }

        let planned = topics.mapValues { folders[$0] ?? FolderNames.cleanPath([$0.category, $0.subcategory]) }
        return profiles.mapValues { _ in FolderNames.unsorted }.merging(withoutTinySubfolders(planned)) { $1 }
            .mapValues { ExistingFolder.matchingCapitals(of: $0, in: existingFolders) }
    }

    /// A student's own folder for a class, recognised by the course code in its name.
    static func classFolders(for topics: Set<Topic>, among folders: [ExistingFolder]) -> [Topic: String] {
        var found: [Topic: String] = [:]
        for topic in topics where topic.category.lowercased() == "school" {
            guard let course = topic.subcategory else { continue }
            found[topic] = folders.first { Courses.mentioned(in: $0.name, from: [course]) != nil }?.name
        }
        return found
    }

    /// A subfolder for a single file is just more clicking, so that file goes in the folder above.
    /// A student's classes keep theirs, because more files for a class are sure to come.
    static func withoutTinySubfolders(_ destinations: [FileItem.ID: String]) -> [FileItem.ID: String] {
        let counts = Dictionary(destinations.values.map { ($0, 1) }, uniquingKeysWith: +)
        let classes = Set(Courses.all.map { FolderNames.cleanPath(["School", Courses.name($0)]) })
        return destinations.mapValues { path in
            guard counts[path] == 1, !classes.contains(path), let folder = path.split(separator: "/").first else { return path }
            return String(folder)
        }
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
