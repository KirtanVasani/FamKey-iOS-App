import Foundation

/// A key plus a readable description of where it is ("7th floor hook", "With Mom", "With you").
struct KeyLocation: Identifiable, Hashable, Sendable {
    let key: CarKey
    let holderName: String

    var id: String { key.id }
    var isAtPlace: Bool { key.holder.placeName != nil }

    func isHeld(by memberID: String) -> Bool {
        key.holder.memberID == memberID
    }
}
