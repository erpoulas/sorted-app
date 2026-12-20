import SwiftUI

/// The title of a list on the Clean up step, with buttons that decide for the whole list.
struct CleanupSectionHeader: View {
    let model: AppModel
    let section: CleanupSection
    let about: String

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(section.rawValue).font(.headline).foregroundStyle(.primary)
                Text(about).font(.callout).fontWeight(.regular).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if model.canTrashExtras(in: section) {
                Button("Trash the Extras") { model.trashExtras(in: section) }
                    .help("Keeps the best copy of each one. Documents aren't marked, so you can decide on those yourself.")
            }
            if model.items(in: section).contains(where: { model.marked.contains($0.id) }) {
                Button("Keep All") { model.keepAll(in: section) }
            }
        }
        .controlSize(.small)
        .padding(.vertical, 4)
    }
}
