import Foundation

/// Joins the raw backend data into `CarSummary` values. Pure function, easy to test.
enum CarSummaryBuilder {
    static func build(
        cars: [Car],
        keys: [CarKey],
        activeTrips: [Trip],
        members: [Member],
        currentMemberID: String
    ) -> [CarSummary] {
        let membersByID = Dictionary(members.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let tripsByCar = Dictionary(
            activeTrips.filter(\.isActive).map { ($0.carId, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        let keysByCar = Dictionary(grouping: keys, by: \.carId)

        return cars
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            .map { car in
                let trip = tripsByCar[car.id]
                let driver = trip.flatMap { membersByID[$0.memberId] }
                let carKeys = (keysByCar[car.id] ?? [])
                    .sorted { $0.label.localizedStandardCompare($1.label) == .orderedAscending }
                    .map { KeyLocation(key: $0, holderName: holderName($0.holder, membersByID, currentMemberID)) }
                return CarSummary(
                    car: car,
                    status: status(for: car, activeTrip: trip),
                    activeTrip: trip,
                    driver: driver,
                    driverName: trip.map { $0.memberId == currentMemberID ? "You" : (driver?.displayName ?? "Someone") },
                    keys: carKeys
                )
            }
    }

    /// The trip is the source of truth for "in use"; the stored status covers service and reservations.
    static func status(for car: Car, activeTrip: Trip?) -> CarStatus {
        if activeTrip != nil { return .inUse }
        return car.status == .inUse ? .available : car.status
    }

    static func holderName(_ holder: KeyHolder, _ members: [String: Member], _ currentMemberID: String) -> String {
        switch holder {
        case .place(let name):
            return name
        case .member(let id):
            if id == currentMemberID { return "With you" }
            return "With \(members[id]?.displayName ?? "a family member")"
        }
    }
}
