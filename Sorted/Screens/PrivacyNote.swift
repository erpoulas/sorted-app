import SwiftUI

/// Why it is safe to point an AI at your own files. True because the app uses Apple's on-device
/// model and has no network permission in Sorted.entitlements.
struct PrivacyNote: View {
    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text("Private by design").fontWeight(.semibold)
                Text("Apple Intelligence reads your files right here on this Mac, even with the Wi-Fi off. Sorted has no permission to use the internet, so it can't send them to Apple or anyone else.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } icon: {
            Image(systemName: "lock.shield").font(.title2).foregroundStyle(.green)
        }
        .font(.callout)
        .multilineTextAlignment(.leading)
        .padding(12)
        .frame(maxWidth: 460, alignment: .leading)
        .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 10))
    }
}
