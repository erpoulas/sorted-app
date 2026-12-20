import AppKit
import SwiftUI

/// Step 4: what changed, and how to undo it.
struct DoneView: View {
    let model: AppModel

    var body: some View {
        let summary = model.summary
        ContentUnavailableView {
            Label(summary.isEmpty ? "Nothing was changed" : "All tidy", systemImage: summary.isEmpty ? "folder" : "checkmark.circle")
        } description: {
            VStack(spacing: 6) {
                if summary.trashedCount > 0 {
                    Text("\(summary.trashedCount.formatted()) items went to the Trash. Empty it to free up \(summary.trashedBytes.formatted(.byteCount(style: .file))).")
                }
                if summary.movedCount > 0 {
                    Text("\(summary.movedCount.formatted()) items moved into the Sorted folder.")
                }
            }
        } actions: {
            if summary.movedCount > 0 {
                Button("Show in Finder") { model.showSortedFolder() }.buttonStyle(.borderedProminent)
            }
            Button("Clean Another Folder") { model.startOver() }
            if !summary.isEmpty {
                Button("Undo the Last Change") { Task { await model.undo() } }
            }
        }
    }
}
