import Foundation

/// A family that shares cars. Everything else belongs to one household.
struct Household: Identifiable, Codable, Hashable, Sendable {
    let id: String
    var name: String
    var inviteCode: String
    /// Where this family keeps keys, in the order they chose ("Hall hook", "Office drawer").
    /// Each family types its own; nothing is filled in.
    var keyPlaces: [String] = []

    init(id: String, name: String, inviteCode: String, keyPlaces: [String] = []) {
        self.id = id
        self.name = name
        self.inviteCode = inviteCode
        self.keyPlaces = keyPlaces
    }

    // Families saved on a phone before key places existed have no `keyPlaces`; read them as empty.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        inviteCode = try container.decode(String.self, forKey: .inviteCode)
        keyPlaces = try container.decodeIfPresent([String].self, forKey: .keyPlaces) ?? []
    }
}
