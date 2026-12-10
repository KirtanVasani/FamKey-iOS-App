import SwiftUI

/// Small capsule button, such as Take on a car tile or Hand Off on a key row.
/// It looks 30pt tall but its tap area is 44pt, as Apple asks.
struct PillButtonStyle: ButtonStyle {
    var prominent = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(prominent ? Palette.onAccent : Palette.text)
            .padding(.horizontal, 12)
            .frame(minHeight: 30)
            .background(prominent ? Palette.accent : Palette.surfaceRaised, in: Capsule())
            .overlay {
                if !prominent { Capsule().strokeBorder(Palette.lineStrong) }
            }
            .padding(.vertical, 7)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    static var pill: PillButtonStyle { PillButtonStyle() }
    static var pillQuiet: PillButtonStyle { PillButtonStyle(prominent: false) }
}
