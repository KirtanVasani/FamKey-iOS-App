import Foundation

/// Groups keys by where they are: the family's places in their order, then other places, then people. Pure function.
enum KeyGroupBuilder {
    static func build(
        summaries: [CarSummary],
        members: [Member],
        currentMemberID: String,
        placeOrder: [String] = []
    ) -> [KeyGroup] {
        var places: [String: [KeyGroup.Item]] = [:]
        var people: [String: [KeyGroup.Item]] = [:]

        for summary in summaries {
            for (index, location) in summary.keys.enumerated() {
                let item = KeyGroup.Item(
                    keyID: location.key.id,
                    carName: summary.car.name,
                    keyLabel: location.key.label,
                    isSpare: index > 0
                )
                switch location.key.holder {
                case .place(let name): places[name, default: []].append(item)
                case .member(let id): people[id, default: []].append(item)
                }
            }
        }

        let orderedPlaces = placeOrder.filter { places[$0] != nil }
            + places.keys.filter { !placeOrder.contains($0) }.sorted()
        let placeGroups = orderedPlaces.map { KeyGroup(title: $0, kind: .place, items: places[$0] ?? []) }

        let namesByID = Dictionary(members.map { ($0.id, $0.displayName) }, uniquingKeysWith: { first, _ in first })
        let personGroups = people.keys
            .map { id in
                KeyGroup(
                    title: id == currentMemberID ? "You" : (namesByID[id] ?? "A family member"),
                    kind: .person(memberID: id),
                    items: people[id] ?? []
                )
            }
            .sorted { lhs, rhs in
                // You first, then by name.
                if lhs.title == "You" { return true }
                if rhs.title == "You" { return false }
                return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
            }

        return placeGroups + personGroups
    }
}
