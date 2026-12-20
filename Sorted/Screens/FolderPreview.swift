import SwiftUI

/// What is inside a folder, drawn as a tree. If it is like another folder, the differences come first.
struct FolderPreview: View {
    let folder: URL
    let comparison: FolderComparison?
    @State private var paths: [String] = []

    var body: some View {
        List {
            if let comparison {
                tree("Only in this folder", comparison.onlyHere, .orange)
                tree("Changed", comparison.changed, .blue)
                tree("Only in \(comparison.firstName)", comparison.onlyInFirst, .secondary)
                tree("The same in both", comparison.same, .secondary)
                Text("Hidden files, like Git history, and downloaded packages weren't compared.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                rows(paths, .primary)
            }
        }
        .task(id: folder) {
            paths = MovableFolders.visibleFiles(in: folder).prefix(200).map { String($0.path.dropFirst(folder.path.count + 1)) }
        }
    }

    @ViewBuilder private func tree(_ title: String, _ paths: [String], _ color: Color) -> some View {
        if !paths.isEmpty {
            Section("\(title) (\(paths.count))") { rows(Array(paths.prefix(200)), color) }
        }
    }

    private func rows(_ paths: [String], _ color: Color) -> some View {
        ForEach(FolderTree.rows(for: paths)) { row in
            Label(row.name, systemImage: row.file == nil ? "folder" : "doc")
                .foregroundStyle(row.file == nil ? .secondary : color)
                .lineLimit(1)
                .truncationMode(.middle)
                .padding(.leading, CGFloat(row.depth) * 14)
        }
    }
}
