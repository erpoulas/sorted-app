import SwiftUI

/// The bottom of the Clean up step: throw away what is marked Trash, or move on.
struct CleanUpBar: View {
    let model: AppModel
    let items: [FileItem]

    var body: some View {
        let bytes = items.reduce(0) { $0 + $1.size }
        HStack {
            VStack(alignment: .leading) {
                Text(items.isEmpty
                    ? "Nothing is marked Trash"
                    : "\(items.count.formatted()) items marked Trash, \(bytes.formatted(.byteCount(style: .file)))")
                    .font(.headline)
                Text("They go to your Mac's Trash, so you can still get them back.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if items.isEmpty {
                Button("Next: Sort") { model.continueToNextStep() }.buttonStyle(.borderedProminent)
            } else {
                Button("Skip") { model.continueToNextStep() }
                Button("Move \(items.count.formatted()) to Trash") { Task { await model.apply(items) } }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding()
    }
}
