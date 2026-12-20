import SwiftUI

struct MainView: View {
    @Bindable var model: AppModel
    @State private var isRestoring = false

    var body: some View {
        content
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationSubtitle(model.folder?.path ?? "No folder chosen")
        .toolbar {
            Button("Choose Folder…", systemImage: "folder") { model.chooseFolder() }
                .disabled(model.isBusy)
            Button("Undo Last Apply", systemImage: "arrow.uturn.backward") { Task { await model.undo() } }
                .disabled(model.isBusy || !model.canUndo)
            Button("Restore…", systemImage: "clock.arrow.circlepath") { isRestoring = true }
                .disabled(model.isBusy || !model.canUndo)
            Button("Scan", systemImage: "magnifyingglass") { Task { await model.scan() } }
                .disabled(model.isBusy || model.folder == nil)
        }
        .labelStyle(.titleAndIcon)
        .sheet(isPresented: $isRestoring) { RestoreView(model: model) }
        .alert("Sorted", isPresented: Binding(
            get: { model.message != nil }, set: { if !$0 { model.message = nil } })
        ) {} message: {
            Text(model.message ?? "")
        }
    }

    @ViewBuilder private var content: some View {
        if let progress = model.progress {
            VStack(spacing: 12) {
                ProgressView(value: progress.fraction) { Text(progress.label).lineLimit(1) }
                    .frame(maxWidth: 400)
                if model.isScanning { Button("Cancel") { model.cancelScan() } }
            }
            .padding()
        } else if let result = model.result {
            TabView {
                Tab("Clean", systemImage: "trash") { CleanView(model: model, result: result) }
                Tab("Sort", systemImage: "folder.badge.gearshape") { SortView(model: model, sort: model.sort) }
            }
        } else if model.folder == nil {
            ContentUnavailableView {
                Label("Choose a folder to clean up", systemImage: "folder")
            } description: {
                Text("Nothing changes until you review the results and press Apply.")
            } actions: {
                Button("Choose Folder…") { model.chooseFolder() }
            }
        } else {
            ContentUnavailableView {
                Label("Ready to scan", systemImage: "magnifyingglass")
            } description: {
                Text("Scanning only reads your files.")
            } actions: {
                Button("Scan") { Task { await model.scan() } }
            }
        }
    }
}
