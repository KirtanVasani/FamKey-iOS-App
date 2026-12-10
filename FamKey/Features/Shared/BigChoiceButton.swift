import SwiftUI

/// A large preset tile so common choices take one tap and no typing, such as "7th floor hook".
struct BigChoiceButton: View {
    let title: String
    var subtitle: String?
    let systemImage: String
    var highlighted = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: systemImage)
                    .font(.title2)
                    .foregroundStyle(highlighted ? Palette.accent : Palette.text.opacity(0.8))
                    .accessibilityHidden(true)
                Spacer(minLength: 12)
                Text(title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Palette.text)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(highlighted ? Palette.accentText : Palette.textMuted)
                        .padding(.top, 2)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 124, alignment: .topLeading)
            .card(
                radius: 22,
                fill: highlighted ? Palette.accentSoft : Color(hex: 0x1A2420),
                stroke: highlighted ? Palette.accent : Palette.lineStrong,
                strokeWidth: highlighted ? 2 : 1
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    HStack {
        BigChoiceButton(title: "7th floor", subtitle: "hook", systemImage: "building.2", highlighted: true) {}
        BigChoiceButton(title: "Still with me", subtitle: "car is parked", systemImage: "person.fill") {}
    }
    .padding()
    .screenBackground()
}
