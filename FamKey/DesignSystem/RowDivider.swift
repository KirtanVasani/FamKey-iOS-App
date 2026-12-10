import SwiftUI

/// Thin line between rows inside a card.
struct RowDivider: View {
    var body: some View {
        Rectangle()
            .fill(Palette.line)
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}
