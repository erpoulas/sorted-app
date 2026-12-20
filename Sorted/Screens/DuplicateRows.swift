import SwiftUI

/// A set of identical files or folders: which copy stays, which go, and why.
struct DuplicateRows: View {
    let model: AppModel
    let group: DuplicateGroup

    var body: some View {
        HStack {
            Text("\(group.files.count) copies of the same \(group.files[0].isFolder ? "folder" : "file")").fontWeight(.medium)
            if group.files.allSatisfy({ model.marked.contains($0.id) }) {
                Label("No copy will be left", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            }
        }
        ForEach(group.files) { file in
            FileRow(model: model, file: file, reason: reason(for: file)).tag(file.id).padding(.leading, 8)
        }
    }

    private func reason(for file: FileItem) -> String {
        if file.id == group.keeper { return group.keeperReason }
        if model.isLoose(file) { return "Extra copy" }
        return "Extra copy, but its folder may need it"
    }
}
