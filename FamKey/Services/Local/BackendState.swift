import Foundation

/// All data held by the local backend. Saved as one JSON file.
struct BackendState: Codable, Sendable {
    var households: [Household] = []
    var members: [Member] = []
    var cars: [Car] = []
    var keys: [CarKey] = []
    var trips: [Trip] = []
    var reservations: [Reservation] = []

    func carIDs(in householdID: String) -> Set<String> {
        Set(cars.filter { $0.householdId == householdID }.map(\.id))
    }

    func activeTrip(forCar carID: String) -> Trip? {
        trips.first { $0.carId == carID && $0.isActive }
    }

    func memberName(_ id: String) -> String? {
        members.first { $0.id == id }?.displayName
    }

    func describe(_ holder: KeyHolder) -> String {
        switch holder {
        case .place(let name): return name
        case .member(let id): return "With \(memberName(id) ?? "a family member")"
        }
    }
}
