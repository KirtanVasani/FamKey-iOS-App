import SwiftUI

/// The vehicle's photo when it has one, otherwise its type's symbol on a dark tile.
struct CarIcon: View {
    let status: CarStatus
    var kind: VehicleKind = .car
    var photoURL: URL?
    var size: CGFloat = 48
    /// Stretch to the full width, for the big photo at the top of a car's page.
    var fillsWidth = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: min(size * 0.25, 22), style: .continuous)
        ZStack {
            Palette.surfaceRaised
            if let photoURL {
                AsyncImage(url: photoURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    symbol
                }
            } else {
                symbol
            }
        }
        .frame(width: fillsWidth ? nil : size, height: size)
        .frame(maxWidth: fillsWidth ? .infinity : nil)
        .clipShape(shape)
        .accessibilityHidden(true)
    }

    private var symbol: some View {
        Image(systemName: kind.symbol)
            .font(.system(size: size * 0.42))
            .foregroundStyle(status.tint.opacity(0.9))
    }
}

#Preview {
    HStack {
        CarIcon(status: .available)
        CarIcon(status: .inUse, size: 64)
    }
    .padding()
    .screenBackground()
}
