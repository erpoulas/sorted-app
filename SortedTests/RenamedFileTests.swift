import Foundation
import Testing
@testable import Sorted

/// Pairing up files that were renamed and changed, like "Homework_6_Lastname.ipynb" and "Homework_6_Lee.ipynb".
struct RenamedFileTests {
    // MARK: Examples

    @Test func aRenamedHomeworkIsPairedUp() {
        let comparison = paired(onlyHere: ["Homework_6_Lee.ipynb"], onlyInFirst: ["Homework_6_Lastname.ipynb"])
        #expect(comparison.changed == ["Homework_6_Lee.ipynb"])
        #expect(comparison.onlyHere.isEmpty)
        #expect(comparison.onlyInFirst.isEmpty)
    }

    @Test func namesAreComparedWithoutCapitals() {
        let comparison = paired(onlyHere: ["NOTES week 2.txt"], onlyInFirst: ["notes week 1.txt"])
        #expect(comparison.changed == ["NOTES week 2.txt"])
    }

    @Test func aDifferentTypeIsNotTheSameFile() {
        let comparison = paired(onlyHere: ["Homework_6.pdf"], onlyInFirst: ["Homework_6.ipynb"])
        #expect(comparison.changed.isEmpty)
    }

    @Test func fourLettersInCommonIsNotEnough() {
        let comparison = paired(onlyHere: ["Homeland.txt"], onlyInFirst: ["Homework.txt"])
        #expect(comparison.changed.isEmpty)
    }

    @Test func twoPossibleMatchesMeansNoGuessing() {
        let comparison = paired(onlyHere: ["Homework_6.ipynb"], onlyInFirst: ["Homework_5.ipynb", "Homework_7.ipynb"])
        #expect(comparison.changed.isEmpty)
        #expect(comparison.onlyInFirst == ["Homework_5.ipynb", "Homework_7.ipynb"])
    }

    @Test func onlyTheFileNameCountsNotItsFolder() {
        let comparison = paired(onlyHere: ["week 2/lab_report.docx"], onlyInFirst: ["week 1/lab_report_draft.docx"])
        #expect(comparison.changed == ["week 2/lab_report.docx"])
    }

    // MARK: Same answers as before

    /// Thousands of made-up folders, from a small set of names so that many of them look alike.
    @Test func givesTheSameAnswersAsTheOldWay() {
        var random = SeededRandom(seed: 42)
        var pairsFound = 0
        for _ in 0..<2000 {
            let onlyHere = randomNames(using: &random)
            let onlyInFirst = randomNames(using: &random).filter { !onlyHere.contains($0) }

            var old = FolderComparison(firstName: "first", onlyHere: onlyHere, onlyInFirst: onlyInFirst)
            OldWay.pairUpRenamedFiles(in: &old)
            let new = paired(onlyHere: onlyHere, onlyInFirst: onlyInFirst)

            #expect(new.changed == old.changed, "onlyHere: \(onlyHere), onlyInFirst: \(onlyInFirst)")
            #expect(new.onlyHere == old.onlyHere, "onlyHere: \(onlyHere), onlyInFirst: \(onlyInFirst)")
            #expect(new.onlyInFirst == old.onlyInFirst, "onlyHere: \(onlyHere), onlyInFirst: \(onlyInFirst)")
            pairsFound += old.changed.count
        }
        // Otherwise both ways could agree only because neither paired anything up.
        #expect(pairsFound > 100, "\(pairsFound) pairs")
    }

    // MARK: Speed

    /// Two big folders with nothing in common used to mean checking every name against every other name.
    @Test func bigFoldersArePairedUpQuickly() {
        let onlyHere = (0..<3000).map { "here \($0).txt" }
        let onlyInFirst = (0..<3000).map { "first \($0).txt" }
        let time = ContinuousClock().measure { _ = paired(onlyHere: onlyHere, onlyInFirst: onlyInFirst) }
        #expect(time < .seconds(1))
    }

    // MARK: Helpers

    private func paired(onlyHere: [String], onlyInFirst: [String]) -> FolderComparison {
        var comparison = FolderComparison(firstName: "first", onlyHere: onlyHere, onlyInFirst: onlyInFirst)
        SimilarFolderFinder.pairUpRenamedFiles(in: &comparison)
        return comparison
    }

    private func randomNames(using random: inout SeededRandom) -> [String] {
        // Names that share their first five letters, names that don't, short names, capitals, a subfolder,
        // and "é" written as one letter and as "e" plus an accent, which look the same.
        let starts = ["Homework_", "homework ", "HOMEW", "Homeland", "notes", "Notes-", "lab", "a", "café ", "cafe\u{301} "]
        let ends = ["", "1", "2", "_final", " (1)"]
        let types = [".py", ".ipynb", ".PY", ".txt", "", ".tar.gz"]
        let folders = ["", "", "", "week 1/", "Week 1/"]
        let count = Int(random.next() % 6)
        let names = (0..<count).map { _ in
            folders[random.pick(folders.count)] + starts[random.pick(starts.count)] + ends[random.pick(ends.count)]
                + types[random.pick(types.count)]
        }
        // A folder can't hold the same path twice.
        var seen: Set<String> = []
        return names.filter { seen.insert($0).inserted }
    }
}

/// The same "random" names on every run, so a failure can be repeated.
private struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        // SplitMix64, a small, well-known way to make random-looking numbers from a seed.
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func pick(_ count: Int) -> Int { Int(next() % UInt64(count)) }
}

/// The pairing as it was before it was made faster, kept word for word to compare against.
private enum OldWay {
    static func pairUpRenamedFiles(in comparison: inout FolderComparison) {
        for path in comparison.onlyHere {
            let matches = comparison.onlyInFirst.filter { areNamedAlike(path, $0) }
            guard matches.count == 1, comparison.onlyHere.filter({ areNamedAlike($0, matches[0]) }).count == 1 else { continue }
            comparison.onlyHere.removeAll { $0 == path }
            comparison.onlyInFirst.removeAll { $0 == matches[0] }
            comparison.changed.append(path)
        }
    }

    static func areNamedAlike(_ first: String, _ second: String) -> Bool {
        let (first, second) = (URL(fileURLWithPath: first.lowercased()), URL(fileURLWithPath: second.lowercased()))
        return first.pathExtension == second.pathExtension
            && first.lastPathComponent.commonPrefix(with: second.lastPathComponent).count >= 5
    }
}
