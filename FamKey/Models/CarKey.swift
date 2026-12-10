import Foundation

/// A physical key (or duplicate) for a car. Named `CarKey` to avoid clashing with generic `Key` names in Swift.
struct CarKey: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let carId: String
    var label: String
    var holder: KeyHolder
}
