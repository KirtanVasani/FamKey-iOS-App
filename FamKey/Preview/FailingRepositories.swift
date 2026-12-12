#if DEBUG
import Foundation

/// Repositories whose listeners fail straight away, to preview error states.
struct FailingRepositories: HouseholdRepository, CarRepository, KeyRepository, TripRepository, ReservationRepository {
    struct Offline: LocalizedError {
        var errorDescription: String? { "You're offline and there's no saved copy yet." }
    }

    private func failing<T>() -> AsyncThrowingStream<T, Error> {
        AsyncThrowingStream { $0.finish(throwing: Offline()) }
    }

    func createHousehold(name: String, adminName: String) async throws -> (Household, Member) { throw Offline() }
    func joinHousehold(inviteCode: String, displayName: String) async throws -> (Household, Member) { throw Offline() }
    func household(id householdID: String) -> AsyncThrowingStream<Household, Error> { failing() }
    func updateKeyPlaces(_ places: [String], in householdID: String) async throws { throw Offline() }
    func members(in householdID: String) -> AsyncThrowingStream<[Member], Error> { failing() }
    func updateMember(_ member: Member) async throws { throw Offline() }
    func leaveHousehold(member: Member) async throws { throw Offline() }

    func cars(in householdID: String) -> AsyncThrowingStream<[Car], Error> { failing() }
    func addCar(_ car: Car, keys: [CarKey]) async throws { throw Offline() }
    func updateCar(_ car: Car) async throws { throw Offline() }
    func deleteCar(id: String, in householdID: String) async throws { throw Offline() }

    func keys(in householdID: String) -> AsyncThrowingStream<[CarKey], Error> { failing() }
    func addKey(_ key: CarKey, in householdID: String) async throws { throw Offline() }
    func updateKey(_ key: CarKey, in householdID: String) async throws { throw Offline() }
    func deleteKey(id: String, in householdID: String) async throws { throw Offline() }
    func handOff(keyID: String, to holder: KeyHolder, by member: Member) async throws { throw Offline() }

    func activeTrips(in householdID: String) -> AsyncThrowingStream<[Trip], Error> { failing() }
    func takeCar(carID: String, keyID: String?, by member: Member) async throws -> Trip { throw Offline() }
    func returnCar(carID: String, by member: Member, keyLeftWith holder: KeyHolder) async throws { throw Offline() }

    func reservations(forCar carID: String, in householdID: String) -> AsyncThrowingStream<[Reservation], Error> { failing() }
    func reserve(_ reservation: Reservation, in householdID: String) async throws { throw Offline() }
    func cancelReservation(id: String, in householdID: String) async throws { throw Offline() }
}
#endif
