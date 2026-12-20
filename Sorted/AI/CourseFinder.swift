import Foundation
import FoundationModels

/// Works out which class a school file belongs to.
enum CourseFinder {
    /// The class with the most topics in the text, if it has enough of them and beats every other class.
    static func strongMatch(for text: String, atLeast minimum: Int, courses: [String]) -> String? {
        let matches = Courses.topicMatches(in: text, from: courses)
        guard let best = matches.first, best.count >= minimum, matches.count == 1 || best.count > matches[1].count
        else { return nil }
        return Courses.name(best.course)
    }

    /// Which class? Goes by the class's topics if they clearly point to one, and otherwise asks the model,
    /// accepting its answer only if at least one of that class's topics is in the file.
    static func course(for profile: FileProfile, name: String, text: String, courses: [String]) async throws -> String? {
        let everything = "\(name) \(profile.summary) \(text)"
        if let course = strongMatch(for: everything, atLeast: 2, courses: courses) { return course }
        let matches = Courses.topicMatches(in: everything, from: courses)
        guard !matches.isEmpty else { return nil }

        let schema = try GenerationSchema(
            root: DynamicGenerationSchema(name: "Class", anyOf: courses.map(Courses.name) + ["Not sure"]), dependencies: [])
        let session = LanguageModelSession(instructions: """
            Decide which of a student's classes a school file belongs to, by comparing the file with the topics \
            each class covers. Classes:
            \(courses.joined(separator: "\n"))
            Answer Not sure if the file doesn't mention any subject, such as "Homework 3".
            """)
        do {
            let answer = try await session.respond(
                to: "File: \(name). \(profile.summary)\nStarts with: \(text.prefix(1500))",
                schema: schema, options: GenerationOptions(sampling: .greedy))
            let course = try answer.content.value(String.self)
            return matches.contains { Courses.name($0.course) == course } ? course : nil
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            return nil  // still School, just not a particular class
        }
    }
}
