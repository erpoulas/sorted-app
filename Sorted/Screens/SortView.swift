import QuickLook
import SwiftUI

struct SortView: View {
    let model: AppModel
    let sort: SortModel
    @State private var isEditingClasses = false
    @State private var isNamingFolder = false
    @State private var newFolderName = ""
    @State private var preview: URL?
    @AppStorage(Courses.isStudentKey) private var isStudent = false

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
        .alert("New folder", isPresented: $isNamingFolder) {
            TextField("Name", text: $newFolderName)
            Button("Add") {
                sort.addFolder(newFolderName)
                newFolderName = ""
            }
            Button("Cancel", role: .cancel) { newFolderName = "" }
        } message: {
            Text("Then drag files into it. It's only made on your Mac if you put something in it.")
        }
        .quickLookPreview($preview, in: sort.items.map(\.file.url))
    }

    private var start: some View {
        let files = model.sortableItems
        return VStack(spacing: 0) {
            ScrollView {
                ContentUnavailableView {
                    Label("Sort \(files.count.formatted()) loose files and folders", systemImage: "folder.badge.gearshape")
                } description: {
                    Text("Folders move as one piece. Code files are never renamed, and code repositories, games and video or 3D projects stay where they are.")
                } actions: {
                    VStack(spacing: 16) {
                        if !model.foldersThatCanStay.isEmpty { StayingFolders(model: model) }
                        studentSwitch
                        PrivacyNote()
                    }
                }
                .padding(.vertical)
            }
            .defaultScrollAnchor(.center, for: .alignment)
            Divider()
            HStack {
                Button("Back") { model.goBackToCleanUp() }
                Spacer()
                Button("Skip") { model.continueToNextStep() }
                Button("Suggest Folders") {
                    sort.start(files, keepImages: model.hasLinkedProjects, existingFolders: model.existingFolders)
                }
                .buttonStyle(.borderedProminent)
                .disabled(files.isEmpty)
            }
            .padding()
        }
    }

    private var studentSwitch: some View {
        VStack(spacing: 8) {
            Toggle("I'm a student, sort school files by class", isOn: $isStudent)
                .toggleStyle(.switch)
                .fixedSize()
                .onChange(of: isStudent) {
                    if isStudent && !Courses.isEdited { isEditingClasses = true }
                }
            if isStudent { Button("Edit My Classes…") { isEditingClasses = true } }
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
            if sort.suggestedNameCount > 0 {
                HStack {
                    Label("Clearer names suggested for \(sort.suggestedNameCount.formatted()) items, based on what's inside them", systemImage: "character.cursor.ibeam")
                    Spacer()
                    Button("Use All Names") { sort.useSuggestedNames(true) }
                    Button("Use None") { sort.useSuggestedNames(false) }
                }
                .padding()
                Divider()
            }
            HSplitView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Your files now").font(.headline).padding(8)
                    List(sort.items) { item in CurrentRow(sort: sort, item: item) { preview = item.file.url } }
                }
                .frame(minWidth: 340)
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("After").font(.headline)
                            Text("Drag files between folders, or click a folder's name to change it.")
                                .font(.callout).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        Button("New Folder…", systemImage: "folder.badge.plus") { isNamingFolder = true }
                    }
                    .padding(8)
                    List(sort.folders, id: \.self) { FolderRow(sort: sort, folder: $0) }
                }
                .frame(minWidth: 300)
            }
            Divider()
            HStack {
                let count = sort.included.count
                Text("\(count.formatted()) of \(sort.items.count.formatted()) items will move. New folders are made in \(model.folder?.lastPathComponent ?? "")/Sorted.").font(.headline)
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
