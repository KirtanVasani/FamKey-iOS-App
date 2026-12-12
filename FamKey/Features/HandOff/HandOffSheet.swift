import SwiftUI

/// Give a key to another family member, or leave it on a hook. One tap moves the key.
struct HandOffSheet: View {
    let key: KeyLocation
    let carName: String
    let recipients: [Member]
    let places: [String]
    let currentMemberID: String
    let endsTrip: Bool
    let onPick: (KeyHolder) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                if endsTrip {
                    NoticeBanner(
                        tone: .info,
                        systemImage: "info.circle.fill",
                        text: "Handing off this key ends your trip. \(carName) will show as free."
                    )
                }

                if !recipients.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel("Give to")
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(recipients) { member in
                                personTile(member)
                            }
                        }
                    }
                }

                if !places.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel("Or leave it at")
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(places, id: \.self) { place in
                                BigChoiceButton(title: place, systemImage: "building.2") {
                                    onPick(.place(place))
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(Palette.sheet.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Palette.sheet)
        .presentationCornerRadius(28)
    }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 10), count: typeSize.isAccessibilitySize ? 1 : 2)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Who gets the key?")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Palette.text)
                Text("\(carName) · \(key.key.label). They'll see it straight away.")
                    .font(.subheadline)
                    .foregroundStyle(Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            Button { dismiss() } label: { Image(systemName: "xmark") }
                .buttonStyle(.circle)
                .accessibilityLabel("Close")
        }
    }

    private func personTile(_ member: Member) -> some View {
        Button {
            onPick(.member(id: member.id))
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                MemberAvatar(member: member, size: 46, tint: Palette.text, fill: Palette.surfaceRaised)
                Spacer(minLength: 16)
                Text(member.id == currentMemberID ? "You" : member.displayName)
                    .font(.headline)
                    .foregroundStyle(Palette.text)
                    .lineLimit(2)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 124, alignment: .topLeading)
            .card(radius: 22)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Give to \(member.id == currentMemberID ? "yourself" : member.displayName)")
    }
}

#if DEBUG
#Preview {
    Text("Vehicle")
        .sheet(isPresented: .constant(true)) {
            HandOffSheet(
                key: KeyLocation(key: CarKey(id: "k", carId: "c", label: "Main key", holder: .member(id: DemoData.dad.id)), holderName: "With you"),
                carName: "Honda City",
                recipients: [DemoData.mom, DemoData.uncle, DemoData.aunt],
                places: DemoData.household.keyPlaces,
                currentMemberID: DemoData.dad.id,
                endsTrip: true,
                onPick: { _ in }
            )
        }
}
#endif
