import SwiftUI

/// Shown at the top of every tab while the phone is offline.
struct OfflineBanner: View {
    let text: String

    var body: some View {
        NoticeBanner(tone: .warning, systemImage: "wifi.slash", text: text)
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 8)
            .background(Palette.background)
    }
}

#if DEBUG
#Preview {
    OfflineBanner(text: "Offline since 9:41 AM. You're seeing the last update this phone got. Taking, returning and reserving need a connection.")
        .frame(maxHeight: .infinity, alignment: .top)
        .screenBackground()
        .preferredColorScheme(.dark)
}
#endif
