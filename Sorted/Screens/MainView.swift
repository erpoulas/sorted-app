import SwiftUI

/// The window: the steps at the top, and the current step below them.
struct MainView: View {
    @Bindable var model: AppModel
    @State private var isRestoring = false

    var body: some View {
        VStack(spacing: 0) {
            StepBar(current: model.step)
            Divider()
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationSubtitle(model.isPractising ? "Practice folder" : model.folder?.path ?? "No folder chosen")
        .toolbar {
            Button("Start Over", systemImage: "arrow.counterclockwise") { model.startOver() }
                .disabled(model.isBusy || model.step == .chooseFolder)
                .help("Go back to choosing a folder")
            Button("Put Files Back…", systemImage: "clock.arrow.circlepath") { isRestoring = true }
                .disabled(model.isBusy || !model.canUndo)
                .help("Undo all or part of an earlier cleanup")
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
        } else {
            switch model.step {
            case .chooseFolder: ChooseFolderView(model: model)
            case .cleanUp: if let result = model.result { CleanView(model: model, result: result) }
            case .sort: SortView(model: model, sort: model.sort)
            case .done: DoneView(model: model)
            }
        }
    }
}
