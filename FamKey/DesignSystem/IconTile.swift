import SwiftUI

/// A rounded square holding an SF Symbol, in front of a row's text.
struct IconTile: View {
    let systemImage: String
    var tint: Color = Palette.accent
    var fill: Color = Palette.surfaceRaised
    var size: CGFloat = 36

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(fill, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            .accessibilityHidden(true)
    }
}
