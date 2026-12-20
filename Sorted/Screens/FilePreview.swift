import QuickLookUI
import SwiftUI

/// Shows the selected file beside the list, so people can look before they decide.
struct FilePreviewPane: View {
    let file: FileItem?

    var body: some View {
        if let file {
            VStack(spacing: 0) {
                QuickLookPreview(url: file.url)
                Divider()
                VStack(spacing: 2) {
                    Text(file.url.lastPathComponent).fontWeight(.medium).lineLimit(2)
                    Text("\(file.type), \(file.size.formatted(.byteCount(style: .file)))").foregroundStyle(.secondary)
                    if let modified = file.modified {
                        Text("Last changed \(modified.formatted(date: .abbreviated, time: .omitted))").foregroundStyle(.secondary)
                    }
                }
                .font(.callout)
                .multilineTextAlignment(.center)
                .padding(10)
            }
        } else {
            ContentUnavailableView("Click a file to see it here", systemImage: "eye")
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
