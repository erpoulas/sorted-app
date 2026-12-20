import SwiftUI

/// Pick files from an earlier Apply to put back where they came from.
struct RestoreView: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var history: [PastApply] = []
    @State private var selected: PastApply.ID?
    @State private var ticked: Set<String> = []
    @State private var status = "Loading…"

    private var past: PastApply? { history.first { $0.id == selected } }

    var body: some View {
        VStack(alignment: .leading) {
            Text("Choose what to put back").font(.headline)
            Picker("Cleanup", selection: $selected) {
                ForEach(history) { past in
                    let count = past.groups.reduce(0) { $0 + $1.files.count }
                    Text("\(past.date.formatted(date: .abbreviated, time: .shortened)), \(count.formatted()) items")
                        .tag(Optional(past.id))
                }
            }
            .onChange(of: selected) { ticked = [] }

            if let past {
                List(past.groups) { group in
                    DisclosureGroup {
                        ForEach(group.files) { file in
                            Toggle(file.path, isOn: binding([file]))
                        }
                    } label: {
                        Toggle(isOn: binding(group.files)) {
                            Text("\(group.name.isEmpty ? "Loose files" : group.name) (\(group.files.count.formatted()))")
                        }
                    }
                }
            } else {
                Text(status).frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            HStack {
                Button("Tick All") { ticked = Set(past?.groups.flatMap(\.files).map(\.id) ?? []) }
                Button("Untick All") { ticked = [] }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                Button("Put Back \(ticked.count.formatted()) Items") {
                    guard let past else { return }
                    let ids = ticked
                    dismiss()
                    Task { await model.restore(ids, from: past) }
                }
                .buttonStyle(.borderedProminent)
                .disabled(ticked.isEmpty)
            }
        }
        .padding()
        .frame(width: 640, height: 520)
        .task {
            do {
                history = try await Task.detached { try FileRestorer.history() }.value
                selected = history.first?.id
                status = "Nothing to put back"
            } catch {
                status = error.localizedDescription
            }
        }
    }

    private func binding(_ files: [PastApply.File]) -> Binding<Bool> {
        Binding {
            files.allSatisfy { ticked.contains($0.id) }
        } set: { on in
            if on { ticked.formUnion(files.map(\.id)) } else { ticked.subtract(files.map(\.id)) }
        }
    }
}
