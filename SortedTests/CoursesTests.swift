import Testing
@testable import Sorted

struct CoursesTests {
    private let courses = [
        "BIOL 1100 Intro to Biology: cells, photosynthesis, genetics",
        "CSCI 1010 Intro to Programming: Python, loops, functions",
    ]

    @Test func aClassNameLeavesOutItsTopics() {
        #expect(Courses.name(courses[0]) == "BIOL 1100 Intro to Biology")
    }

    @Test(arguments: ["BIOL 1100 notes", "biol1100_lab.pdf", "BIOL_1100"])
    func aClassCodeIsFoundHoweverItIsWritten(text: String) {
        #expect(Courses.mentioned(in: text, from: courses) == courses[0])
    }

    @Test func twoClassCodesAreTooUnclearToPickOne() {
        #expect(Courses.mentioned(in: "BIOL 1100 and CSCI 1010", from: courses) == nil)
    }

    @Test func theClassWithTheMostTopicsComesFirst() {
        let matches = Courses.topicMatches(in: "loops and functions in a genetics program", from: courses)
        #expect(matches.map(\.course) == [courses[1], courses[0]])
        #expect(matches.map(\.count) == [2, 1])
    }
}
