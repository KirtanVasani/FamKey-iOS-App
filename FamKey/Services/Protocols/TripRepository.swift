import Foundation

protocol TripRepository: Sendable {
    func activeTrips(in householdID: String) -> AsyncThrowingStream<[Trip], Error>
    /// Atomic: if two people take the same car at once, exactly one succeeds and the other gets `FamKeyError.carAlreadyInUse`.
    func takeCar(carID: String, keyID: String?, by member: Member) async throws -> Trip
    /// Ends the trip, marks the car available and moves the driver's keys to `holder`.
    func returnCar(carID: String, by member: Member, keyLeftWith holder: KeyHolder) async throws
}
