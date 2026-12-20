import SwiftUI

/// Files that belong together, such as copies or versions, drawn inside the folders they are in.
struct FileGroupRows: View {
    let model: AppModel
    let title: String
    let files: [FileItem]
    let note: (FileItem) -> String?

    private var tree: [FolderTree.Row] { FolderTree.rows(for: files.map(path)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).fontWeight(.semibold)
            if files.allSatisfy({ model.marked.contains($0.id) }) {
                Label("None will be left", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            }
        }
        .padding(.top, 6)
        .listRowSeparator(.hidden)
        ForEach(tree) { row in
            Group {
                if let file = files.first(where: { path($0) == row.file }) {
                    FileRow(model: model, file: file, note: note(file), showsLocation: false).tag(file.id)
                } else {
                    Label(row.name, systemImage: "folder").foregroundStyle(.secondary)
                }
            }
            .padding(.leading, CGFloat(row.depth) * 22 + 6)
            .listRowSeparator(.hidden)
        }
    }

    private func path(_ file: FileItem) -> String { FolderPath.names(to: file.url, root: model.folder).joined(separator: "/") }
}
