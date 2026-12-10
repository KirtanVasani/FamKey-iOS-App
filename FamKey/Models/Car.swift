import Foundation

struct Car: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let householdId: String
    var name: String
    var plate: String
    var photoURL: URL?
    var status: CarStatus
}
