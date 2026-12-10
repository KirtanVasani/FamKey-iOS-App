import SwiftUI

/// A person's initials in a circle. The tint says what they're doing (for example amber while driving).
struct InitialsAvatar: View {
    let name: String
    var size: CGFloat = 36
    var tint: Color = Palette.accentText
    var fill: Color = Color(hex: 0x1F3A2B)

    private var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap(\.first).map(String.init).joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }

    var body: some View {
        Text(initials)
            .font(.system(size: size * 0.38, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(fill, in: Circle())
            .accessibilityHidden(true)
    }
}

#Preview {
    HStack {
        InitialsAvatar(name: "Mom")
        InitialsAvatar(name: "Uncle Raj", tint: Palette.amber, fill: Palette.amberSoft)
    }
    .padding()
    .screenBackground()
}
