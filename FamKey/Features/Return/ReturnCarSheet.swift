import SwiftUI

/// "Where did you leave the key?" with big preset tiles. One tap returns the car.
struct ReturnCarSheet: View {
    let carName: String
    let places: [String]
    var people: [Member] = []
    let onPlace: (KeyHolder) -> Void
    let onKeepKey: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Showing the list of people after "Gave it to…" is tapped. Screen state only.
    @State private var isPickingPerson = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                if isPickingPerson {
                    peopleList
                } else {
                    choices
                }
                if places.isEmpty && !isPickingPerson {
                    Text("No key places yet. An admin can add them under Vehicles & Key Places, for example \"Hall hook\".")
                        .font(.footnote)
                        .foregroundStyle(Palette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("One tap returns it.")
                    .font(.footnote)
                    .foregroundStyle(Palette.textMuted)
                    .frame(maxWidth: .infinity)
            }
            .padding(20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Palette.sheet.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Palette.sheet)
        .presentationCornerRadius(28)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text(isPickingPerson ? "Who has the key?" : "Where did you leave the key?")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Returning \(carName)")
                    .font(.subheadline)
                    .foregroundStyle(Palette.textMuted)
            }
            Spacer(minLength: 12)
            Button {
                if isPickingPerson { isPickingPerson = false } else { dismiss() }
            } label: {
                Image(systemName: isPickingPerson ? "chevron.left" : "xmark")
            }
            .buttonStyle(.circle)
            .accessibilityLabel(isPickingPerson ? "Back" : "Close")
        }
    }

    private var choices: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: typeSize.isAccessibilitySize ? 1 : 2)
        return LazyVGrid(columns: columns, spacing: 10) {
            ForEach(Array(places.enumerated()), id: \.element) { index, place in
                BigChoiceButton(
                    title: place,
                    systemImage: "building.2",
                    highlighted: index == 0
                ) {
                    onPlace(.place(place))
                }
            }
            BigChoiceButton(title: "Still with me", subtitle: "it's parked", systemImage: "person.fill") {
                onKeepKey()
            }
            if !people.isEmpty {
                BigChoiceButton(title: "Gave it to…", subtitle: "pick a person", systemImage: "arrow.left.arrow.right") {
                    withAnimation(.easeOut(duration: 0.2)) { isPickingPerson = true }
                }
            }
        }
    }

    private var peopleList: some View {
        VStack(spacing: 0) {
            ForEach(Array(people.enumerated()), id: \.element.id) { index, person in
                if index > 0 { RowDivider() }
                Button {
                    onPlace(.member(id: person.id))
                } label: {
                    HStack(spacing: 12) {
                        MemberAvatar(member: person, size: 40)
                        Text(person.displayName)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Palette.text)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Palette.textFaint)
                    }
                    .frame(minHeight: 56)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .card()
    }
}

#if DEBUG
#Preview {
    Text("Vehicles")
        .sheet(isPresented: .constant(true)) {
            ReturnCarSheet(
                carName: "Honda City",
                places: DemoData.household.keyPlaces,
                people: [DemoData.mom, DemoData.uncle],
                onPlace: { _ in },
                onKeepKey: {}
            )
        }
}
#endif
