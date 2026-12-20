import SwiftUI

/// The top of the Clean up step: how much space there is to gain, and a button that jumps to each list.
struct CleanupOverview: View {
    let model: AppModel
    let jump: (CleanupSection) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(headline).font(.title2).fontWeight(.semibold)
                Text("Green stays. Red goes to the Trash. Documents always start on Keep, so only you can choose to trash one.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !model.filledSections.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(model.filledSections) { section in
                        Button { jump(section) } label: {
                            HStack {
                                Label(section.rawValue, systemImage: section.symbol)
                                Spacer()
                                Text(model.count(in: section).formatted()).fontWeight(.semibold).monospacedDigit()
                            }
                        }
                        .help("Go to \(section.rawValue)")
                    }
                }
                .controlSize(.large)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var headline: String {
        let bytes = model.bytesToFree
        return bytes > 0 ? "You could free up \(bytes.formatted(.byteCount(style: .file)))" : "No extra copies or junk here"
    }
}
