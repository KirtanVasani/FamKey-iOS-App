import SwiftUI

/// 44pt round icon button, used for back, close and add.
struct CircleButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(prominent ? Palette.onAccent : Palette.text)
            .frame(width: 44, height: 44)
            .background(prominent ? Palette.accent : Palette.surface, in: Circle())
            .overlay {
                if !prominent { Circle().strokeBorder(Palette.line) }
            }
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

extension ButtonStyle where Self == CircleButtonStyle {
    static var circle: CircleButtonStyle { CircleButtonStyle() }
    static var circleProminent: CircleButtonStyle { CircleButtonStyle(prominent: true) }
}
