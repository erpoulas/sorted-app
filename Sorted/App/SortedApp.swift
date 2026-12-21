import SwiftUI

/// Where the app starts. The tests run inside the app, so when they do, it starts with no window
/// and no Dock icon: nothing pops up on the screen while they run.
@main
enum Launcher {
    static func main() {
        // Xcode sets this when it starts the app to run the tests.
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            NSApplication.shared.setActivationPolicy(.prohibited)
            NSApplication.shared.run()
        } else {
            SortedApp.main()
        }
    }
}

struct SortedApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        Window("Sorted", id: "main") {
            MainView(model: model)
                .frame(minWidth: 720, minHeight: 480)
        }
        .defaultSize(width: 960, height: 700)
    }
}
