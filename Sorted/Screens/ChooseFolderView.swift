import SwiftUI

/// Step 1. Choosing a folder starts the scan, so there is no separate button to find.
struct ChooseFolderView: View {
    let model: AppModel

    var body: some View {
        ContentUnavailableView {
            Label("Which folder is a mess?", systemImage: "folder.badge.questionmark")
        } description: {
            Text("Start with one of these, or pick any folder. Nothing changes until you say so.")
        } actions: {
            VStack(spacing: 14) {
                HStack {
                    ForEach(CommonFolder.allCases) { place in
                        Button(place.rawValue, systemImage: place.symbol) { chooseFolder(startingAt: place) }
                    }
                }
                .controlSize(.large)
                HStack {
                    Button("Another Folder…") { chooseFolder() }
                    if let folder = model.folder, !model.isPractising {
                        Button("Scan \(folder.lastPathComponent) Again") { Task { await model.scan() } }
                    }
                }
                HStack(spacing: 4) {
                    Text("Just looking?")
                    Button("Try it on a practice folder") { Task { await model.practice() } }
                        .buttonStyle(.link)
                        .help("Opens a made-up messy folder, so none of your own files are touched")
                }
                PrivacyNote().padding(.top, 12)
            }
        }
    }

    private func chooseFolder(startingAt place: CommonFolder? = nil) {
        guard model.chooseFolder(startingAt: place) else { return }
        Task { await model.scan() }
    }
}
