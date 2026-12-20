import SwiftUI

/// Step 2: look through copies, junk and big files, and choose what to throw away.
struct CleanView: View {
    @Bindable var model: AppModel
    let result: ScanResult
    @State private var selected: FileItem.ID?

    private var selectedFile: FileItem? {
        (result.files + result.junk + result.duplicateFolders.flatMap(\.files)).first { $0.id == selected }
    }

    var body: some View {
        VStack(spacing: 0) {
            HSplitView {
                list.frame(minWidth: 440, maxWidth: .infinity)
                FilePreviewPane(file: selectedFile, root: model.folder).frame(minWidth: 220, idealWidth: 300, maxWidth: 460, maxHeight: .infinity)
            }
            Divider()
            CleanUpBar(model: model, items: model.cleanSelection)
        }
    }

    private var list: some View {
        List(selection: $selected) {
            if !model.duplicateFolders.isEmpty {
                Section {
                    ForEach(model.duplicateFolders) { copies($0, of: "folder") }
                } header: {
                    header("Copied folders", about: "Every file inside is exactly the same, so one folder is enough.")
                }
            }
            Section {
                ForEach(model.duplicates) { copies($0, of: "file") }
                if model.duplicates.isEmpty { Text("None found").foregroundStyle(.secondary) }
            } header: {
                header("Copies", about: "These files are exactly the same inside, so one of each is enough.")
            }
            if !model.versions.isEmpty { versions }
            if !model.installers.isEmpty { installers }
            Section {
                ForEach(result.junk) { FileRow(model: model, file: $0, reason: "Not needed on a Mac").tag($0.id) }
                if result.junk.isEmpty { Text("None found").foregroundStyle(.secondary) }
            } header: {
                header("Leftover junk", about: "Bits that Windows and Office leave behind.")
            }
            Section {
                ForEach(model.bigFiles) { FileRow(model: model, file: $0, reason: nil).tag($0.id) }
                if model.bigFiles.isEmpty { Text("None found").foregroundStyle(.secondary) }
            } header: {
                HStack {
                    header("Big files", about: "We won't pick any of these for you. Check if you still need them.")
                    Spacer()
                    Text("Over")
                    TextField("Size in MB", value: $model.bigFileMB, format: .number).labelsHidden().frame(width: 56)
                    Stepper("MB", value: $model.bigFileMB, in: 1...1_000_000, step: 50)
                }
            }
            if !result.skippedFolders.isEmpty || !result.codeFolders.isEmpty || result.unreadableFiles > 0 { leftAlone }
        }
    }

    private var versions: some View {
        Section {
            ForEach(model.versions) { group in
                FileGroupRows(model: model, title: "\(group.files.count) versions of \(group.name)", files: group.files) { file in
                    file.id == group.files.first?.id ? "Newest" : "Older version"
                }
            }
        } header: {
            header("Old versions", about: "These look like drafts of the same thing. You choose which ones to trash.")
        }
    }

    private var installers: some View {
        Section {
            ForEach(model.installers) { installer in
                FileRow(
                    model: model, file: installer.file,
                    reason: installer.isInstalled ? "You already have this app" : "Can't find this app on your Mac")
                    .tag(installer.id)
            }
        } header: {
            header("App installers", about: "Once an app is installed, you don't need the file it came in.")
        }
    }

    private func copies(_ group: DuplicateGroup, of kind: String) -> some View {
        FileGroupRows(model: model, title: "\(group.files.count) copies of the same \(kind)", files: group.files) { file in
            if file.id == group.keeper { return group.keeperReason }
            return model.isLoose(file) ? "Extra copy" : "Extra copy, but its folder may need it"
        }
    }

    private var leftAlone: some View {
        Section("Left alone") {
            if result.unreadableFiles > 0 { Text("\(result.unreadableFiles) files couldn't be read") }
            if !result.codeFolders.isEmpty {
                DisclosureGroup("\(result.codeFolders.count) code folders. Nothing inside them is ever changed.") {
                    ForEach(result.codeFolders) { Text($0.url.path).foregroundStyle(.secondary) }
                }
            }
            DisclosureGroup("\(result.skippedFolders.count) app packages or unreadable folders") {
                ForEach(result.skippedFolders, id: \.self) { Text($0).foregroundStyle(.secondary) }
            }
        }
    }

    private func header(_ title: String, about: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.headline).foregroundStyle(.primary)
            Text(about).font(.callout).fontWeight(.regular)
        }
        .padding(.vertical, 4)
    }
}
