import Foundation

/// Every key in one place (a hook) or with one person, for the Keys tab.
struct KeyGroup: Identifiable, Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        case place
        case person(memberID: String)
    }

    struct Item: Identifiable, Hashable, Sendable {
        let keyID: String
        let carName: String
        let keyLabel: String
        /// True for keys other than the car's first one, so the screen can mark them "spare".
        let isSpare: Bool

        var id: String { keyID }
    }

    /// The place name, or the person's display name ("You" for the current person).
    let title: String
    let kind: Kind
    let items: [Item]

    var id: String {
        switch kind {
        case .place: return "place:\(title)"
        case .person(let memberID): return "person:\(memberID)"
        }
    }
}
