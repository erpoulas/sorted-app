import SwiftUI

/// Step 1. Choosing a folder starts the scan, so there is no separate button to find.
struct ChooseFolderView: View {
    let model: AppModel

    var body: some View {
        ContentUnavailableView {
            Label("Which folder is a mess?", systemImage: "folder.badge.questionmark")
        } description: {
            Text("Downloads or Desktop is a good place to start. Your files never leave this Mac, and nothing changes until you say so.")
        } actions: {
            if let folder = model.folder {
                Button("Scan \(folder.lastPathComponent)") { Task { await model.scan() } }
                    .buttonStyle(.borderedProminent)
                Button("Choose Another Folder…") { chooseFolder() }
            } else {
                Button("Choose Folder…") { chooseFolder() }.buttonStyle(.borderedProminent)
            }
        }
    }

    private func chooseFolder() {
        guard model.chooseFolder() else { return }
        Task { await model.scan() }
    }
}
