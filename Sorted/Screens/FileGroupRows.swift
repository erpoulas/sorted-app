import SwiftUI

/// Files that belong together, such as copies or versions, with a warning if all of them would go.
struct FileGroupRows: View {
    let model: AppModel
    let title: String
    let files: [FileItem]
    let reason: (FileItem) -> String

    var body: some View {
        HStack {
            Text(title).fontWeight(.medium)
            if files.allSatisfy({ model.marked.contains($0.id) }) {
                Label("None will be left", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            }
        }
        ForEach(files) { file in
            FileRow(model: model, file: file, reason: reason(file)).tag(file.id).padding(.leading, 8)
        }
    }
}
