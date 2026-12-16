import SwiftUI

/// A small white "G" badge for Google buttons. Google's own logo artwork isn't bundled, so this is a plain letter.
struct GoogleMark: View {
    var size: CGFloat = 22

    var body: some View {
        Text("G")
            .font(.system(size: size * 0.62, weight: .bold, design: .rounded))
            .foregroundStyle(Color(red: 0.26, green: 0.52, blue: 0.96))
            .frame(width: size, height: size)
            .background(.white, in: Circle())
            .accessibilityHidden(true)
    }
}

#Preview {
    GoogleMark().padding().background(Palette.accent)
}
