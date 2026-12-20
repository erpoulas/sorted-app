import Foundation

/// The classes school files can be sorted into, one per line as "CODE 1234 Name: topics it covers".
/// The topics help the AI match files that don't mention the class. Editable in the Sort tab.
enum Courses {
    private static let key = "courses"
    static let isStudentKey = "isStudent"

    /// Students can have their school files sorted by class. Everyone else never sees any of this.
    static var isStudent: Bool { UserDefaults.standard.bool(forKey: isStudentKey) }

    /// False until someone saves their own list.
    static var isEdited: Bool { UserDefaults.standard.string(forKey: key) != nil }

    static var text: String {
        get { UserDefaults.standard.string(forKey: key) ?? examples }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    /// The classes to sort by. Empty for anyone who isn't a student.
    static var all: [String] {
        guard isStudent else { return [] }
        return text.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    /// The folder name for a class: the line without its topics.
    static func name(_ course: String) -> String {
        course.split(separator: ":").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? course
    }

    /// The one course named in the text, as "CSCI 1010", "csci1010" or "CSCI_1010". Nil if none or several.
    static func mentioned(in text: String, from courses: [String]) -> String? {
        let found = courses.filter { course in
            let code = course.split(separator: " ").prefix(2).joined(separator: "[ _-]?")
            return text.range(of: "(?<![a-z])\(code)(?![0-9])", options: [.regularExpression, .caseInsensitive]) != nil
        }
        return found.count == 1 ? found[0] : nil
    }

    /// How many of each class's topics appear in the text, best first. Classes with none are left out.
    static func topicMatches(in text: String, from courses: [String]) -> [(course: String, count: Int)] {
        courses.map { course in
            let topics = course.split(separator: ":").dropFirst().joined().split(separator: ",")
            let count = topics.filter { topic in
                var word = topic.trimmingCharacters(in: .whitespaces)
                if word.count > 4, word.hasSuffix("s") { word.removeLast() }  // "sockets" also finds "socket"
                let pattern = "(?<![a-z0-9])" + NSRegularExpression.escapedPattern(for: word) + "(s|es)?(?![a-z0-9])"
                return text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
            }.count
            return (course, count)
        }.filter { $0.count > 0 }.sorted { $0.count > $1.count }
    }

    /// Made-up examples. Press Edit Classes in the Sort tab to put in your own.
    private static let examples = """
        ARTH 1200 Art History: Renaissance, Impressionism, paintings, sculpture, museums
        BIOL 1100 Intro to Biology: cells, photosynthesis, genetics, evolution, mitosis
        CSCI 1010 Intro to Programming: Python, loops, functions, variables
        ECON 1000 Microeconomics: supply, demand, markets, elasticity, prices
        HIST 1500 World History: empires, trade routes, Silk Road, revolutions
        MATH 1300 Calculus: limits, derivatives, integrals
        """
}
