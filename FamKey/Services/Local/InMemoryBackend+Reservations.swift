import Foundation

extension InMemoryBackend: ReservationRepository {
    nonisolated func reservations(forCar carID: String, in householdID: String) -> AsyncThrowingStream<[Reservation], Error> {
        observe { state in
            state.reservations.filter { $0.carId == carID }.sorted { $0.startAt < $1.startAt }
        }
    }

    func reserve(_ reservation: Reservation, in householdID: String) async throws {
        try mutate { state, _ in
            try ReservationRules.validate(reservation, against: state.reservations)
            state.reservations.removeAll { $0.id == reservation.id }
            state.reservations.append(reservation)
        }
    }

    func cancelReservation(id: String, in householdID: String) async throws {
        mutate { state, _ in state.reservations.removeAll { $0.id == id } }
    }
}
