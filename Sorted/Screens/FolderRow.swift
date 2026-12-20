import SwiftUI

/// Right side: a folder and what will be in it.
struct FolderRow: View {
    let sort: SortModel
    let folder: String
    @State private var name = ""
    @State private var isOpen = false

    var body: some View {
        let files = sort.included.filter { $0.destination == folder }
        DisclosureGroup(isExpanded: $isOpen) {
            ForEach(files) { item in
                HStack {
                    if item.file.isFolder { Image(systemName: "folder.fill") }
                    Text(item.finalName).lineLimit(1).truncationMode(.middle)
                    Spacer()
                }
                .draggable(item.id)
                .contextMenu {
                    Menu("Move To") {
                        ForEach(sort.folders, id: \.self) { other in Button(other) { sort.move([item.id], to: other) } }
                    }
                }
            }
        } label: {
            HStack {
                Image(systemName: "folder")
                if sort.isAlreadyThere(folder) {
                    Text(folder)
                    Text("Already there").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                } else {
                    TextField("Folder", text: $name).textFieldStyle(.plain).onSubmit { sort.rename(folder, to: name) }
                }
                Text(files.count.formatted()).foregroundStyle(.secondary)
            }
            .contentShape(Rectangle())
        }
        .dropDestination(for: String.self) { ids, _ in
            sort.move(ids, to: folder)
            return true
        }
        .onAppear { name = folder }
    }
}
