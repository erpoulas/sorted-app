import SwiftUI

/// Step 2: look through copies, junk and big files, and choose what to throw away.
struct CleanView: View {
    @Bindable var model: AppModel
    let result: ScanResult
    @State private var selected: FileItem.ID?

    private var selectedFile: FileItem? {
        (result.files + result.junk + result.duplicateFolders.flatMap(\.files) + result.similarFolders.flatMap(\.files))
            .first { $0.id == selected }
    }

    private var comparison: FolderComparison? {
        guard let selectedFile else { return nil }
        return result.similarFolders.compactMap { $0.comparison(for: selectedFile) }.first
    }

    var body: some View {
        VStack(spacing: 0) {
            HSplitView {
                list.frame(minWidth: 440, maxWidth: .infinity)
                FilePreviewPane(file: selectedFile, root: model.folder, comparison: comparison)
                    .frame(minWidth: 220, idealWidth: 300, maxWidth: 460, maxHeight: .infinity)
            }
            Divider()
            CleanUpBar(model: model, items: model.cleanSelection)
        }
    }

    private var list: some View {
        ScrollViewReader { scroller in
            VStack(spacing: 0) {
                CleanupOverview(model: model) { section in withAnimation { scroller.scrollTo(section, anchor: .top) } }
                Divider()
                sections
            }
        }
    }

    private var sections: some View {
        List(selection: $selected) {
            if !model.duplicateFolders.isEmpty {
                Section {
                    ForEach(model.duplicateFolders) { copies($0, of: "folder") }
                } header: {
                    header(.copiedFolders, about: "Exactly the same inside, so one is enough.")
                }
            }
            if !model.similarFolders.isEmpty { similarFolders }
            Section {
                ForEach(model.duplicates) { copies($0, of: "file") }
                if model.duplicates.isEmpty { Text("None found").foregroundStyle(.secondary) }
            } header: {
                header(.copies, about: "Exactly the same inside, so one is enough.")
            }
            if !model.versions.isEmpty { versions }
            if !model.installers.isEmpty { installers }
            Section {
                ForEach(result.junk) { FileRow(model: model, file: $0, note: "Not needed on a Mac").tag($0.id) }
                if result.junk.isEmpty { Text("None found").foregroundStyle(.secondary) }
            } header: {
                header(.junk, about: "Left behind by Windows. Never documents.")
            }
            Section {
                ForEach(model.bigFiles) { FileRow(model: model, file: $0, note: nil).tag($0.id) }
                if model.bigFiles.isEmpty { Text("None found").foregroundStyle(.secondary) }
            } header: {
                HStack {
                    header(.bigFiles, about: "Do you still need these? You choose.")
                    Spacer()
                    Text("Over")
                    TextField("Size in MB", value: $model.bigFileMB, format: .number).labelsHidden().frame(width: 56)
                    Stepper("MB", value: $model.bigFileMB, in: 1...1_000_000, step: 50)
                }
            }
            if !result.skippedFolders.isEmpty || !result.codeFolders.isEmpty || result.unreadableFiles > 0 { leftAlone }
        }
        .contextMenu(forSelectionType: FileItem.ID.self) { ids in
            Button("Open") { open(ids) }.disabled(ids.isEmpty)
        } primaryAction: { open($0) }  // a double-click
    }

    private func open(_ ids: Set<FileItem.ID>) {
        for id in ids { FileOpener.open(URL(fileURLWithPath: id)) }
    }

    private var versions: some View {
        Section {
            ForEach(model.versions) { group in
                FileGroupRows(model: model, title: "\(group.files.count) versions of \(group.name)", files: group.files) { file in
                    [file.id == group.files.first?.id ? "Newest" : "Older", lastChanged(file)].compactMap { $0 }.joined(separator: ", ")
                }
            }
        } header: {
            header(.oldVersions, about: "Drafts of the same thing. You choose.")
        }
    }

    private var installers: some View {
        Section {
            ForEach(model.installers) { installer in
                FileRow(
                    model: model, file: installer.file,
                    note: installer.isInstalled ? "You already have this app" : "Can't find this app on your Mac")
                    .tag(installer.id)
            }
        } header: {
            header(.installers, about: "Not needed once the app is installed.")
        }
    }

    private func copies(_ group: DuplicateGroup, of kind: String) -> some View {
        FileGroupRows(model: model, title: "\(group.files.count) copies of the same \(kind)", files: group.files) { file in
            if file.id == group.keeper { return "Best one to keep: \(group.keeperReason.prefix(1).lowercased() + group.keeperReason.dropFirst())" }
            return model.isLoose(file) ? nil : "Its folder may need it"
        }
    }

    private var similarFolders: some View {
        Section {
            ForEach(model.similarFolders) { group in
                FileGroupRows(model: model, title: "\(group.files.count) folders that are almost the same", files: group.files) { folder in
                    group.comparison(for: folder).map(differences)
                }
            }
        } header: {
            header(.similarFolders, about: "Click one to see what's different. You choose.")
        }
    }

    private func differences(_ comparison: FolderComparison) -> String {
        if comparison.changed.isEmpty && comparison.onlyHere.isEmpty { return "Everything in it is also in \(comparison.firstName)" }
        let parts = [(comparison.same.count, "the same"), (comparison.changed.count, "changed"), (comparison.onlyHere.count, "only in here")]
        return "Compared with \(comparison.firstName): " + parts.filter { $0.0 > 0 }.map { "\($0.0) \($0.1)" }.joined(separator: ", ")
    }

    private func lastChanged(_ file: FileItem) -> String? {
        file.modified.map { "last changed \($0.formatted(date: .abbreviated, time: .omitted))" }
    }

    private var leftAlone: some View {
        Section("Left alone") {
            if result.unreadableFiles > 0 { Text("\(result.unreadableFiles) files couldn't be read") }
            if !result.codeFolders.isEmpty {
                DisclosureGroup("\(result.codeFolders.count) code folders. Nothing inside them is ever changed.") {
                    ForEach(result.codeFolders) { Text($0.url.path).foregroundStyle(.secondary) }
                }
            }
            if !result.skippedFolders.isEmpty {
                DisclosureGroup("\(result.skippedFolders.count) app packages or unreadable folders") {
                    ForEach(result.skippedFolders, id: \.self) { Text($0).foregroundStyle(.secondary) }
                }
            }
        }
    }

    private func header(_ section: CleanupSection, about: String) -> some View {
        CleanupSectionHeader(model: model, section: section, about: about)
            .id(section)  // where the overview's buttons jump to
    }
}
