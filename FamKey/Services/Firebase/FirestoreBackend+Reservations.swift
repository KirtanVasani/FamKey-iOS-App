import FirebaseFirestore
import Foundation

extension FirestoreBackend: ReservationRepository {
    func reservations(forCar carID: String, in householdID: String) -> AsyncThrowingStream<[Reservation], Error> {
        listen({ self.reservations(householdID).whereField("carId", isEqualTo: carID) }) { documents in
            documents.compactMap(FirestoreFields.reservation).sorted { $0.startAt < $1.startAt }
        }
    }

    func reserve(_ reservation: Reservation, in householdID: String) async throws {
        let carRef = cars(householdID).document(reservation.carId)
        let reservationRef = reservations(householdID).document(reservation.id)
        let now = Date()

        try await transaction { transaction in
            let car = try transaction.getDocument(carRef)
            guard car.exists else { throw FamKeyError.notFound }
            // Drop slots that already ended so the car document stays small.
            let upcoming = FirestoreFields.reservationSlots(car).filter { $0.endAt > now }
            try ReservationRules.validate(reservation, against: upcoming)

            var slots: [String: Any] = [:]
            for slot in upcoming where slot.id != reservation.id {
                slots[slot.id] = FirestoreFields.slotData(slot)
            }
            slots[reservation.id] = FirestoreFields.slotData(reservation)

            transaction.setData(FirestoreFields.reservationData(reservation), forDocument: reservationRef)
            transaction.updateData(["reservationSlots": slots], forDocument: carRef)
        }
    }

    func cancelReservation(id: String, in householdID: String) async throws {
        let reservationRef = reservations(householdID).document(id)
        try await transaction { transaction in
            guard let reservation = FirestoreFields.reservation(try transaction.getDocument(reservationRef)) else {
                throw FamKeyError.notFound
            }
            transaction.updateData(
                [FieldPath(["reservationSlots", id]): FieldValue.delete()],
                forDocument: self.cars(householdID).document(reservation.carId)
            )
            transaction.deleteDocument(reservationRef)
        }
    }
}
