import AppKit
import QuickLookUI
import SwiftUI

/// Shows the selected file and the folder it is in, so people can look before they decide.
struct FilePreviewPane: View {
    let file: FileItem?
    let root: URL?
    var comparison: FolderComparison?  // only for a folder that is like a newer one

    var body: some View {
        if let file {
            VStack(spacing: 0) {
                FolderTrail(file: file.url, root: root)
                Divider()
                if file.isFolder { FolderPreview(folder: file.url, comparison: comparison) } else { QuickLookPreview(url: file.url) }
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
            HStack {
                Button("Open") { FileOpener.open(file.url) }
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([file.url]) }
            }
            .padding(.top, 4)
        }
        .font(.callout)
        .multilineTextAlignment(.center)
        .padding(10)
    }
}

/// Where the file is, as "Downloads > School > Notes". Clicking a folder opens it in Finder.
private struct FolderTrail: View {
    let file: URL
    let root: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("In this folder. Click one to open it.").font(.caption).foregroundStyle(.secondary)
            Label { Text(trail).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "folder.fill") }
                .fontWeight(.medium)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .help(file.deletingLastPathComponent().path)
        .environment(\.openURL, OpenURLAction { folder in
            NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: folder.path)
            return .handled
        })
    }

    /// One piece of text with a link for each folder, so a long path can wrap onto more lines.
    private var trail: AttributedString {
        var trail = AttributedString()
        for folder in FolderPath.folders(to: file, root: root) {
            if !trail.characters.isEmpty { trail += AttributedString(" › ") }
            var name = AttributedString(folder.lastPathComponent)
            name.link = folder
            trail += name
        }
        return trail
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
