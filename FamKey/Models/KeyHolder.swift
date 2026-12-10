import Foundation

/// Where a key is right now: on a fixed place (for example "7th floor hook") or with a member.
enum KeyHolder: Codable, Hashable, Sendable {
    case place(String)
    case member(id: String)

    var memberID: String? {
        if case .member(let id) = self { return id }
        return nil
    }

    var placeName: String? {
        if case .place(let name) = self { return name }
        return nil
    }
}
