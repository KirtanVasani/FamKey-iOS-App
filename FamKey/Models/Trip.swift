import Foundation

/// One use of a car. `endedAt` is nil while the car is still in use. Dates are stored in UTC (`Date` is UTC).
struct Trip: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let carId: String
    let memberId: String
    let startedAt: Date
    var endedAt: Date?
    var keyReturnedTo: String?

    var isActive: Bool { endedAt == nil }
}
