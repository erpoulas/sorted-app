import AppKit
import QuickLookUI
import SwiftUI

/// Shows the selected file and the folder it is in, so people can look before they decide.
struct FilePreviewPane: View {
    let file: FileItem?
    let root: URL?

    var body: some View {
        if let file {
            VStack(spacing: 0) {
                FolderTrail(file: file.url, root: root)
                Divider()
                if file.isFolder { FolderPreview(folder: file.url) } else { QuickLookPreview(url: file.url) }
                Divider()
                details(of: file)
            }
        } else {
            ContentUnavailableView("Click a file to see it here", systemImage: "eye")
        }
    }

    private func details(of file: FileItem) -> some View {
        VStack(spacing: 2) {
            Text(file.url.lastPathComponent).fontWeight(.medium).lineLimit(2)
            Text("\(file.type), \(file.size.formatted(.byteCount(style: .file)))").foregroundStyle(.secondary)
            if let modified = file.modified {
                Text("Last changed \(modified.formatted(date: .abbreviated, time: .omitted))").foregroundStyle(.secondary)
            }
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([file.url]) }.padding(.top, 4)
        }
        .font(.callout)
        .multilineTextAlignment(.center)
        .padding(10)
    }
}

/// Where the file is, as "Downloads > School > Notes".
private struct FolderTrail: View {
    let file: URL
    let root: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("In this folder").font(.caption).foregroundStyle(.secondary)
            Label(FolderTrail.names(for: file, root: root).joined(separator: " › "), systemImage: "folder.fill")
                .fontWeight(.medium)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .help(file.deletingLastPathComponent().path)
    }

    static func names(for file: URL, root: URL?) -> [String] {
        let folder = file.deletingLastPathComponent()
        guard let root, folder.path.hasPrefix(root.path) else { return [folder.lastPathComponent] }
        return [root.lastPathComponent] + folder.path.dropFirst(root.path.count).split(separator: "/").map(String.init)
    }
}

/// What is inside a folder.
private struct FolderPreview: View {
    let folder: URL
    @State private var names: [String] = []

    var body: some View {
        List(names, id: \.self) { Text($0).lineLimit(1).truncationMode(.middle) }
            .task(id: folder) {
                names = MovableFolders.visibleFiles(in: folder).prefix(200)
                    .map { String($0.path.dropFirst(folder.path.count + 1)) }.sorted()
            }
    }
}

/// The same preview Finder shows when you press the space bar.
private struct QuickLookPreview: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> QLPreviewView {
        let view = QLPreviewView(frame: .zero, style: .compact) ?? QLPreviewView()
        view.previewItem = url as NSURL
        return view
    }

    func updateNSView(_ view: QLPreviewView, context: Context) {
        if view.previewItem?.previewItemURL != url { view.previewItem = url as NSURL }
    }
}
