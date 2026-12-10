import SwiftUI

/// One hook or one person, with a chip for each key there.
struct KeyGroupCard: View {
    let group: KeyGroup

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                switch group.kind {
                case .place:
                    Image(systemName: "building.2")
                        .foregroundStyle(Palette.accent)
                        .accessibilityHidden(true)
                case .person:
                    InitialsAvatar(name: group.title, size: 32, tint: Palette.amber, fill: Palette.amberSoft)
                }
                Text(group.title)
                    .font(.headline)
                    .foregroundStyle(Palette.text)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(group.items.count == 1 ? "1 key" : "\(group.items.count) keys")
                    .font(.footnote)
                    .foregroundStyle(Palette.textMuted)
            }

            FlowLayout(spacing: 6) {
                ForEach(group.items) { item in
                    HStack(spacing: 5) {
                        Text(item.carName)
                            .fontWeight(.medium)
                            .foregroundStyle(Palette.text)
                        Text(item.keyLabel.lowercased())
                            .foregroundStyle(Palette.textMuted)
                    }
                    .font(.subheadline)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 32)
                    .background(Palette.surfaceRaised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .card(radius: 20)
    }
}
