import SwiftUI

@main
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
