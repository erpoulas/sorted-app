import AppKit
import Testing
@testable import Sorted

/// The tests run inside the app, so the app must stay out of sight while they do.
@MainActor
struct LauncherTests {
    @Test func noWindowShowsWhileTestsRun() {
        #expect(NSApplication.shared.windows.filter(\.isVisible).isEmpty)
    }

    @Test func noDockIconShowsWhileTestsRun() {
        #expect(NSApplication.shared.activationPolicy() == .prohibited)
    }
}
