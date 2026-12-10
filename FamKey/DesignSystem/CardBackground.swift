import SwiftUI

/// The rounded, bordered surface every card in FamKey sits on.
struct CardBackground: ViewModifier {
    var radius: CGFloat = 18
    var fill: Color = Palette.surface
    var stroke: Color = Palette.line
    var strokeWidth: CGFloat = 1

    func body(content: Content) -> some View {
        content
            .background(fill, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(stroke, lineWidth: strokeWidth)
            )
    }
}

extension View {
    func card(radius: CGFloat = 18, fill: Color = Palette.surface, stroke: Color = Palette.line, strokeWidth: CGFloat = 1) -> some View {
        modifier(CardBackground(radius: radius, fill: fill, stroke: stroke, strokeWidth: strokeWidth))
    }

    /// Dark screen background that reaches under the safe areas.
    func screenBackground() -> some View {
        background(Palette.background.ignoresSafeArea())
    }
}
