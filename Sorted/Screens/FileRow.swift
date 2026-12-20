import SwiftUI

/// One file with a Keep or Trash switch, and the reason behind the suggestion.
struct FileRow: View {
    let model: AppModel
    let file: FileItem
    let reason: String?

    private var isGoingToTrash: Bool { model.marked.contains(file.id) }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isGoingToTrash ? "trash.circle.fill" : "checkmark.circle.fill")
                .font(.title3)
                .foregroundStyle(isGoingToTrash ? .red : .green)
            VStack(alignment: .leading, spacing: 1) {
                Text(file.url.lastPathComponent)
                    .strikethrough(isGoingToTrash)
                    .foregroundStyle(isGoingToTrash ? .secondary : .primary)
                Text([reason, location].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .truncationMode(.middle)
            Spacer(minLength: 8)
            Text(file.size, format: .byteCount(style: .file)).monospacedDigit().foregroundStyle(.secondary)
            Picker("What to do with \(file.url.lastPathComponent)", selection: Binding(
                get: { isGoingToTrash }, set: { model.setMarked([file], $0) })
            ) {
                Text("Keep").tag(false)
                Text("Trash").tag(true)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
        }
        .padding(.vertical, 2)
        .help(file.url.path)
    }

    /// Nil for files right inside the chosen folder.
    private var location: String? {
        let parent = file.url.deletingLastPathComponent().path
        guard let root = model.folder?.path, parent != root else { return nil }
        return "in " + parent.dropFirst(root.count + 1)
    }
}
