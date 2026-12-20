import QuickLook
import SwiftUI

struct CleanView: View {
    @Bindable var model: AppModel
    let result: ScanResult
    @State private var preview: URL?

    var body: some View {
        VStack(spacing: 0) {
            list
            Divider()
            CleanUpBar(model: model, items: model.cleanSelection)
        }
        .quickLookPreview($preview, in: model.bigFiles.map(\.url))
    }

    private var list: some View {
        List {
            Section {
                ForEach(model.duplicates) { DuplicateRows(model: model, group: $0) }
                if model.duplicates.isEmpty { Text("None found").foregroundStyle(.secondary) }
            } header: {
                header("Duplicates", count: model.duplicates.count, items: model.duplicates.flatMap { group in
                    group.files.filter { $0.id != group.keeper }
                })
            }
            Section {
                ForEach(result.junk) { FileRow(model: model, file: $0) }
                if result.junk.isEmpty { Text("None found").foregroundStyle(.secondary) }
            } header: {
                header("Leftover junk", count: result.junk.count, items: result.junk)
            }
            Section {
                ForEach(model.bigFiles) { file in
                    HStack {
                        FileRow(model: model, file: file)
                        Button("Quick Look", systemImage: "eye") { preview = file.url }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                            .help("Quick Look")
                    }
                }
                if model.bigFiles.isEmpty { Text("None found").foregroundStyle(.secondary) }
            } header: {
                HStack {
                    Text("Big files (\(model.bigFiles.count))")
                    Spacer()
                    Text("At least")
                    TextField("Size in MB", value: $model.bigFileMB, format: .number)
                        .labelsHidden()
                        .frame(width: 64)
                    Stepper("MB", value: $model.bigFileMB, in: 1...1_000_000, step: 50)
                }
            }
            if !result.skippedFolders.isEmpty || result.unreadableFiles > 0 {
                Section("Left alone") {
                    if result.unreadableFiles > 0 { Text("\(result.unreadableFiles) files couldn't be read") }
                    DisclosureGroup("\(result.skippedFolders.count) project, package or unreadable folders") {
                        ForEach(result.skippedFolders, id: \.self) { Text($0).foregroundStyle(.secondary) }
                    }
                }
            }
        }
    }

    private func header(_ title: String, count: Int, items: [FileItem]) -> some View {
        HStack {
            Text("\(title) (\(count.formatted()))")
            Spacer()
            Button("Select All") { model.setMarked(items, true) }
            Button("Select None") { model.setMarked(items, false) }
        }
        .buttonStyle(.link)
    }
}

struct DuplicateRows: View {
    let model: AppModel
    let group: DuplicateGroup

    var body: some View {
        HStack {
            Text("\(group.files.count) identical files").fontWeight(.medium)
            if group.files.allSatisfy({ model.marked.contains($0.id) }) {
                Label("No copy will be kept", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
        }
        ForEach(group.files) { file in
            HStack {
                FileRow(model: model, file: file)
                if file.id == group.keeper {
                    Text("Keeping").foregroundStyle(.green)
                } else {
                    Button("Keep This One") { model.keep(file, in: group) }.buttonStyle(.link)
                }
            }
            .padding(.leading)
        }
    }
}

/// A ticked row goes to the Trash when the button at the bottom is pressed.
struct FileRow: View {
    let model: AppModel
    let file: FileItem

    var body: some View {
        HStack {
            Toggle("Move \(file.url.lastPathComponent) to Trash", isOn: Binding(
                get: { model.marked.contains(file.id) }, set: { model.setMarked([file], $0) }))
                .labelsHidden()
            VStack(alignment: .leading) {
                Text(file.url.lastPathComponent)
                Text(location).font(.caption).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .truncationMode(.middle)
            .help("\(file.url.path)\n\(file.type)")
            Spacer()
            if let modified = file.modified {
                Text(modified, format: .dateTime.year().month().day()).foregroundStyle(.secondary)
            }
            Text(file.size, format: .byteCount(style: .file))
                .monospacedDigit()
                .frame(width: 80, alignment: .trailing)
        }
    }

    private var location: String {
        let parent = file.url.deletingLastPathComponent().path
        return parent == model.folder?.path ? "Top level" : String(parent.dropFirst((model.folder?.path.count ?? 0) + 1))
    }
}

/// The bottom of the Clean up step: throw away what is ticked, or move on.
struct CleanUpBar: View {
    let model: AppModel
    let items: [FileItem]

    var body: some View {
        let bytes = items.reduce(0) { $0 + $1.size }
        HStack {
            VStack(alignment: .leading) {
                Text("\(items.count.formatted()) items selected, \(bytes.formatted(.byteCount(style: .file))) to free up")
                    .font(.headline)
                Text("Items go to the Trash, so you can still get them back.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if items.isEmpty {
                Button("Next: Sort") { model.continueToNextStep() }.buttonStyle(.borderedProminent)
            } else {
                Button("Skip") { model.continueToNextStep() }
                Button("Move \(items.count.formatted()) to Trash") { Task { await model.apply(items) } }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding()
    }
}
