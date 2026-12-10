import Foundation

/// Version 1.1. The double-booking check already lives in `ReservationRules`.
protocol ReservationRepository: Sendable {
    func reservations(forCar carID: String, in householdID: String) -> AsyncThrowingStream<[Reservation], Error>
    /// Atomic: checks for overlaps and writes in one step.
    func reserve(_ reservation: Reservation, in householdID: String) async throws
    func cancelReservation(id: String, in householdID: String) async throws
}
