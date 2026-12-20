import SwiftUI

/// Left side of the plan: a file as it is now, what the AI saw in it, and a clearer name. Untick it to leave it there.
struct CurrentRow: View {
    let sort: SortModel
    let item: SortItem
    let showPreview: () -> Void

    var body: some View {
        HStack(alignment: .top) {
            Toggle("Move \(item.currentName)", isOn: Binding(
                get: { item.isIncluded }, set: { on in sort.setIncluded(on) { $0.id == item.id } }))
                .labelsHidden()
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    if item.file.isFolder { Image(systemName: "folder.fill") }
                    Button(item.currentName) { FileOpener.open(item.file.url) }.buttonStyle(.link).help("Open this file")
                }
                Text(item.profile?.summary ?? "The AI couldn't read this one")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .help(item.profile?.summary ?? "")
                if item.suggestedName != nil { renameLine }
            }
            .lineLimit(1)
            .truncationMode(.middle)
            Spacer(minLength: 4)
            Button("Preview \(item.currentName)", systemImage: "eye", action: showPreview)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
        }
        .padding(.vertical, 2)
    }

    private var renameLine: some View {
        HStack(spacing: 4) {
            Toggle("Rename to", isOn: Binding(get: { item.usesNewName }, set: { sort.setUsesNewName($0, for: item.id) }))
            TextField("New name", text: Binding(get: { item.newName }, set: { sort.setNewName($0, for: item.id) }))
                .textFieldStyle(.roundedBorder)
                .foregroundStyle(item.usesNewName ? .primary : .secondary)
            Text(item.fileExtension).foregroundStyle(.secondary)
        }
        .font(.callout)
        .controlSize(.small)
    }
}
