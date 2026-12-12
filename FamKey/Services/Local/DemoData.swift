import Foundation

/// A sample family so the app has something to show before the shared backend exists.
/// Join with invite code DEMO42 to try it.
enum DemoData {
    static let householdID = "demo-household"
    static let inviteCode = "DEMO42"

    static let seventh = "Hall key hook"
    static let tenth = "Office drawer"
    static let household = Household(id: householdID, name: "Demo Family", inviteCode: inviteCode, keyPlaces: [seventh, tenth])
    static let dad = Member(id: "demo-dad", householdId: householdID, displayName: "Dad", role: .admin)
    static let mom = Member(id: "demo-mom", householdId: householdID, displayName: "Mom", role: .member)
    static let uncle = Member(id: "demo-uncle", householdId: householdID, displayName: "Uncle", role: .admin)
    static let aunt = Member(id: "demo-aunt", householdId: householdID, displayName: "Aunt", role: .member)
    static let cousin = Member(id: "demo-cousin", householdId: householdID, displayName: "Cousin", role: .member)

    static func state(now: Date = Date()) -> BackendState {
        func car(_ id: String, _ name: String, _ plate: String, _ status: CarStatus = .available, kind: VehicleKind = .car) -> Car {
            let parts = name.split(separator: " ", maxSplits: 1).map(String.init)
            return Car(
                id: id, householdId: householdID, name: name, plate: plate, photoURL: nil, status: status,
                kind: kind, make: parts.first ?? "", model: parts.count > 1 ? parts[1] : ""
            )
        }

        let cars = [
            car("car-city", "Honda City", "GJ 01 AB 1234"),
            car("car-fortuner", "Toyota Fortuner", "GJ 01 CD 5678", .inUse),
            car("car-swift", "Maruti Swift", "GJ 01 EF 9012"),
            car("car-creta", "Hyundai Creta", "GJ 01 GH 3456", .inService),
            car("car-seltos", "Honda Activa", "GJ 01 JK 7890", kind: .scooter),
        ]

        let keys = [
            CarKey(id: "key-city-1", carId: "car-city", label: "Main key", holder: .place(seventh)),
            CarKey(id: "key-city-2", carId: "car-city", label: "Spare key", holder: .place(tenth)),
            CarKey(id: "key-fortuner-1", carId: "car-fortuner", label: "Main key", holder: .member(id: mom.id)),
            CarKey(id: "key-fortuner-2", carId: "car-fortuner", label: "Spare key", holder: .place(tenth)),
            CarKey(id: "key-swift-1", carId: "car-swift", label: "Main key", holder: .place(seventh)),
            CarKey(id: "key-creta-1", carId: "car-creta", label: "Main key", holder: .member(id: uncle.id)),
            CarKey(id: "key-seltos-1", carId: "car-seltos", label: "Main key", holder: .place(tenth)),
            CarKey(id: "key-seltos-2", carId: "car-seltos", label: "Spare key", holder: .place(tenth)),
        ]

        let trips = [
            Trip(id: "trip-fortuner", carId: "car-fortuner", memberId: mom.id,
                 startedAt: now.addingTimeInterval(-45 * 60), endedAt: nil, keyReturnedTo: nil),
        ]

        return BackendState(
            households: [household],
            members: [dad, mom, uncle, aunt, cousin],
            cars: cars,
            keys: keys,
            trips: trips,
            reservations: []
        )
    }
}
