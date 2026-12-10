import Foundation

struct Reservation: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let carId: String
    let memberId: String
    var startAt: Date
    var endAt: Date
    var note: String
}
