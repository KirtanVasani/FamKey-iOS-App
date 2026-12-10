import SwiftUI

/// Full-width mint button for the one main action on a screen.
struct PrimaryButtonStyle: ButtonStyle {
    var height: CGFloat = 56

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(isEnabled ? Palette.onAccent : Palette.textFaint)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(
                isEnabled ? Palette.accent : Palette.surfaceRaised,
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}
