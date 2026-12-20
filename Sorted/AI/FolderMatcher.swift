import FoundationModels

/// Asks the AI whether files belong in a folder that is already there.
enum FolderMatcher {
    @Generable
    struct SecondLook {
        @Guide(description: "What kind of files the folder is for")
        var purpose: String
        @Guide(description: "Whether this file is that same kind")
        var belongs: Bool
    }

    private static let none = "None of these"
    private static let options = GenerationOptions(sampling: .greedy)

    /// The best folder for a file, or nil if none of them suits it. It asks twice, because the model
    /// likes to pick something even when nothing fits.
    static func folder(for topic: String, example: String, among folders: [ExistingFolder]) async throws -> ExistingFolder? {
        let folders = Array(folders.prefix(40))  // more than that won't fit in one question
        guard !folders.isEmpty else { return nil }
        do {
            guard let best = try await bestGuess(for: topic, example: example, among: folders) else { return nil }
            let session = LanguageModelSession(instructions: """
                Someone has a folder called "\(best.name)" with files such as \(best.examples.joined(separator: ", ")). \
                Decide whether another file is the same kind of thing and belongs in it.
                """)
            let answer = try await session.respond(to: "The file: \(example) (\(topic))", generating: SecondLook.self, options: options)
            return answer.content.belongs ? best : nil
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            return nil  // it gets a new folder instead
        }
    }

    private static func bestGuess(for topic: String, example: String, among folders: [ExistingFolder]) async throws -> ExistingFolder? {
        let choices = DynamicGenerationSchema(name: "Folder", anyOf: folders.map(\.name) + [none])
        let schema = try GenerationSchema(
            root: DynamicGenerationSchema(name: "Answer", properties: [.init(name: "folder", schema: choices)]), dependencies: [])
        let session = LanguageModelSession(instructions: """
            You put files into folders that someone already made. Pick the folder made for this kind of file. \
            Most files don't belong in any of them: then answer \(none). \
            Their folders, with examples of what is inside:
            \(folders.map { "\($0.name): \($0.examples.joined(separator: ", "))" }.joined(separator: "\n"))
            """)
        let answer = try await session.respond(to: "Topic: \(topic)\nExample: \(example)", schema: schema, options: options)
        let name = try answer.content.value(String.self, forProperty: "folder")
        return folders.first { $0.name == name }
    }
}
