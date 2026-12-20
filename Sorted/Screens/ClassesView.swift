import SwiftUI

/// Where students list their classes.
struct ClassesView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var text = Courses.text

    var body: some View {
        VStack(alignment: .leading) {
            Text("Your classes").font(.headline)
            Text("Put one class on each line: its code and name, then a colon and a few topics. The topics help the AI spot files that don't mention the class. The list starts with made-up examples, so replace them with yours.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            TextEditor(text: $text).font(.body.monospaced())
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                Button("Save") {
                    if text != Courses.text {
                        Courses.text = text
                        ProfileCache.clear()  // earlier answers used the old list
                    }
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .frame(width: 480, height: 460)
    }
}
