import Foundation

/// Reservations for the same car must never overlap.
/// Ranges are half-open: one booking may end at 10:00 and the next start at 10:00.
enum ReservationRules {
    static func overlaps(_ a: Reservation, _ b: Reservation) -> Bool {
        a.carId == b.carId && a.startAt < b.endAt && b.startAt < a.endAt
    }

    static func validate(_ new: Reservation, against existing: [Reservation]) throws {
        guard new.startAt < new.endAt else { throw FamKeyError.invalidReservationRange }
        if existing.contains(where: { $0.id != new.id && overlaps($0, new) }) {
            throw FamKeyError.reservationOverlaps
        }
    }
}
