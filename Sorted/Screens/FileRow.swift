import SwiftUI

/// One file with a Keep or Trash switch, and a note about it.
struct FileRow: View {
    let model: AppModel
    let file: FileItem
    let note: String?
    var showsLocation = true  // not needed in a folder drawing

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
                if !caption.isEmpty { Text(caption).font(.caption).foregroundStyle(.secondary) }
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

    private var caption: String {
        let location = showsLocation ? "In " + FolderPath.names(to: file.url, root: model.folder).dropLast().joined(separator: " › ") : nil
        return [location, note].compactMap { $0 }.joined(separator: " · ")
    }
}
