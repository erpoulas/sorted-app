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
                HStack(spacing: 4) {
                    if file.isFolder { Image(systemName: "folder.fill") }
                    Text(file.url.lastPathComponent)
                }
                .strikethrough(isGoingToTrash)
                .foregroundStyle(isGoingToTrash ? .secondary : .primary)
                HStack(spacing: 4) {
                    Image(systemName: "folder")
                    Text(location)
                    if let reason { Text("· \(reason)") }
                }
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

    /// The folder it is in, starting from the chosen one: "Downloads/School".
    private var location: String {
        let parent = file.url.deletingLastPathComponent()
        guard let root = model.folder else { return parent.lastPathComponent }
        return root.lastPathComponent + parent.path.dropFirst(root.path.count)
    }
}
