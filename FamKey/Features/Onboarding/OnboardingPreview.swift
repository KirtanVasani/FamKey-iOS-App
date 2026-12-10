import SwiftUI

/// Three sample rows on the welcome screen that show what FamKey answers at a glance. Decorative.
struct OnboardingPreview: View {
    private struct Row: Identifiable {
        let id: String
        let tint: Color
        let detail: String
        let opacity: Double
    }

    private let rows = [
        Row(id: "Creta", tint: Palette.accent, detail: "Key on 7th floor hook", opacity: 1),
        Row(id: "Swift", tint: Palette.amber, detail: "Papa since 10:20", opacity: 0.75),
        Row(id: "City", tint: Palette.blue, detail: "Reserved from 18:00", opacity: 0.5),
    ]

    var body: some View {
        VStack(spacing: 8) {
            ForEach(rows) { row in
                HStack(spacing: 12) {
                    Circle().fill(row.tint).frame(width: 8, height: 8)
                    Text(row.id)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.text)
                    Spacer()
                    Text(row.detail)
                        .font(.footnote)
                        .foregroundStyle(Palette.textMuted)
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 46)
                .card(radius: 16)
                .opacity(row.opacity)
            }
        }
        .accessibilityHidden(true)
    }
}
