import Foundation
import Testing
@testable import Sorted

@MainActor
struct WizardTests {
    private let folder: TemporaryFolder
    private let model = AppModel()

    init() throws {
        folder = try TemporaryFolder()
        try folder.add("notes.txt")
        model.open(folder.url)
    }

    @Test func aFolderHasToBeScannedFirst() {
        #expect(model.step == .chooseFolder)
    }

    @Test func aFinishedScanLeadsToCleaningUp() async {
        await model.scan()
        #expect(model.step == .cleanUp)
    }

    @Test func skippingEveryStepChangesNothing() async {
        await model.scan()
        model.continueToNextStep()
        #expect(model.step == .sort)
        model.continueToNextStep()
        #expect(model.step == .done)
        #expect(model.summary.isEmpty)
        #expect(folder.contains("notes.txt"))
    }

    @Test func goingBackKeepsTheScan() async {
        await model.scan()
        model.continueToNextStep()
        model.goBackToCleanUp()
        #expect(model.step == .cleanUp)
        #expect(model.result != nil)
    }

    @Test func startingOverForgetsTheScan() async {
        await model.scan()
        model.startOver()
        #expect(model.step == .chooseFolder)
        #expect(model.result == nil)
    }
}
