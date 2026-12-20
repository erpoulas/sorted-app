import SwiftUI

struct SortView: View {
    let model: AppModel
    let sort: SortModel
    @State private var isEditingClasses = false

    var body: some View {
        Group {
            if let problem = Classifier.problem {
                ContentUnavailableView {
                    Label("AI isn't ready", systemImage: "sparkles")
                } description: {
                    Text(problem)
                } actions: {
                    Button("Finish Without Sorting") { model.continueToNextStep() }
                }
            } else if let progress = sort.progress {
                VStack(spacing: 12) {
                    ProgressView(value: progress.fraction) { Text(progress.label) }.frame(maxWidth: 400)
                    Text("Files already read are remembered if you stop.").foregroundStyle(.secondary)
                    Button("Stop") { sort.reset() }
                }
            } else if sort.items.isEmpty {
                start
            } else {
                review
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $isEditingClasses) { ClassesView() }
    }

    private var start: some View {
        let files = model.sortableItems
        return ContentUnavailableView {
            Label("Sort \(files.count.formatted()) loose files and folders", systemImage: "folder.badge.gearshape")
        } description: {
            Text("Apple Intelligence reads each one on this Mac and suggests where it goes. Folders move as one piece. Code repositories, game projects and video or 3D projects stay where they are.")
        } actions: {
            Button("Suggest Folders") { sort.start(files, keepImages: model.hasLinkedProjects) }
                .buttonStyle(.borderedProminent)
                .disabled(files.isEmpty)
            Button("Edit My Classes…") { isEditingClasses = true }
            Button("Back") { model.goBackToCleanUp() }
            Button("Finish Without Sorting") { model.continueToNextStep() }
        }
    }

    private var review: some View {
        VStack(spacing: 0) {
            if sort.keptImages {
                HStack {
                    Text("Images and folders of images are unticked because your video or 3D projects may use them.")
                    Spacer()
                    Button("Tick Images") { sort.setIncluded(true) { $0.isImage } }
                    Button("Untick Images") { sort.setIncluded(false) { $0.isImage } }
                }
                .padding()
                Divider()
            }
            HSplitView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Now").font(.headline).padding(8)
                    List(sort.items) { CurrentRow(sort: sort, item: $0) }
                }
                .frame(minWidth: 280)
                VStack(alignment: .leading, spacing: 0) {
                    Text("After: drag files between folders, or click a folder name to change it").font(.headline).padding(8)
                    List(sort.folders, id: \.self) { FolderRow(sort: sort, folder: $0) }
                }
                .frame(minWidth: 360)
            }
            Divider()
            HStack {
                let count = sort.included.count
                Text("\(count.formatted()) of \(sort.items.count.formatted()) items will move into \(model.folder?.lastPathComponent ?? "")/Sorted").font(.headline)
                Spacer()
                Button("Back") { sort.reset() }
                Button("Move \(count.formatted()) Items") { Task { await model.applySort() } }
                    .buttonStyle(.borderedProminent)
                    .disabled(count == 0)
            }
            .padding()
        }
    }
}

/// Left side: where the file is now. Untick it to leave it there.
private struct CurrentRow: View {
    let sort: SortModel
    let item: SortItem

    var body: some View {
        Toggle(isOn: Binding(get: { item.isIncluded }, set: { on in sort.setIncluded(on) { $0.id == item.id } })) {
            VStack(alignment: .leading) {
                if item.file.isFolder {
                    Label(item.file.url.lastPathComponent, systemImage: "folder.fill")
                } else {
                    Text(item.file.url.lastPathComponent)
                }
                Text(item.profile?.summary ?? "The AI couldn't read this one").font(.caption).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .truncationMode(.middle)
        }
        .help(item.profile?.summary ?? "")
    }
}

/// Right side: a folder and what will be in it.
private struct FolderRow: View {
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
                    if let suggested = item.suggestedName {
                        Toggle("Rename", isOn: Binding(
                            get: { item.usesSuggestedName }, set: { sort.setSuggestedName($0, for: item.id) }))
                            .help("Use the suggested name: \(suggested)")
                    }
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
                TextField("Folder", text: $name).textFieldStyle(.plain).onSubmit { sort.rename(folder, to: name) }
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

private struct ClassesView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var text = Courses.text

    var body: some View {
        VStack(alignment: .leading) {
            Text("One class per line: code, name, then a colon and topics it covers").font(.headline)
            TextEditor(text: $text).font(.body.monospaced())
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                Button("Save") {
                    if text != Courses.text {
                        Courses.text = text
                        ProfileCache.clear()  // earlier answers used the old list
                    }
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .frame(width: 480, height: 460)
    }
}
