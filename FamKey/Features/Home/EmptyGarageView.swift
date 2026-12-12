import SwiftUI

/// Shown before any car is added. Admins get the button; members are told who can add cars.
struct EmptyGarageView: View {
    let isAdmin: Bool
    let onAddCar: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: "car.side.fill")
                .font(.system(size: 30))
                .foregroundStyle(Palette.accent)
                .frame(width: 72, height: 72)
                .card(radius: 22)
                .accessibilityHidden(true)
            Text("No vehicles yet")
                .font(.title3.weight(.bold))
                .foregroundStyle(Palette.text)
                .padding(.top, 18)
            Text(isAdmin
                 ? "Two quick steps: add the places your family keeps keys (a hook, a drawer), then add each vehicle and its keys. Everyone sees them the moment you save."
                 : "Ask an admin to add the family's vehicles. They'll show up here straight away.")
                .font(.subheadline)
                .foregroundStyle(Palette.textMuted)
                .multilineTextAlignment(.center)
                .padding(.top, 8)
            if isAdmin {
                Button(action: onAddCar) {
                    Label("Set up vehicles & key places", systemImage: "plus")
                        .padding(.horizontal, 12)
                }
                .buttonStyle(PrimaryButtonStyle(height: 50))
                .fixedSize()
                .padding(.top, 20)
            }
        }
        .padding(.vertical, 32)
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity)
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Palette.lineStrong, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
        )
    }
}

#Preview {
    EmptyGarageView(isAdmin: true, onAddCar: {})
        .padding()
        .screenBackground()
}
