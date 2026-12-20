import SwiftUI

/// Lets someone choose which of their own folders stay put and take in more files.
struct StayingFolders: View {
    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Folders you already have").fontWeight(.semibold)
            Text("Ticked folders stay where they are, and files that fit can go into them. The rest get sorted too.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(model.foldersThatCanStay) { folder in
                        Toggle(folder.url.lastPathComponent, isOn: Binding(
                            get: { model.stays(folder) }, set: { model.setStays(folder, $0) }))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 110)
            .fixedSize(horizontal: false, vertical: model.foldersThatCanStay.count < 5)
        }
        .font(.callout)
        .multilineTextAlignment(.leading)
        .padding(12)
        .frame(maxWidth: 460, alignment: .leading)
        .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 10))
    }
}
