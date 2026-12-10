import Foundation

/// Turns raw reservations into upcoming bookings grouped by day. Pure function, easy to test.
enum BookingAgenda {
    static func build(
        reservations: [Reservation],
        cars: [Car],
        members: [Member],
        currentMemberID: String,
        now: Date,
        calendar: Calendar = .current
    ) -> [BookingDay] {
        let carNames = Dictionary(cars.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        let memberNames = Dictionary(members.map { ($0.id, $0.displayName) }, uniquingKeysWith: { first, _ in first })

        let items = reservations
            .filter { $0.endAt > now && carNames[$0.carId] != nil }
            .sorted { $0.startAt < $1.startAt }
            .map { reservation in
                BookingItem(
                    reservation: reservation,
                    carName: carNames[reservation.carId] ?? "",
                    memberName: reservation.memberId == currentMemberID
                        ? "You"
                        : (memberNames[reservation.memberId] ?? "A family member"),
                    isMine: reservation.memberId == currentMemberID,
                    isNow: reservation.startAt <= now && now < reservation.endAt
                )
            }

        // A booking that started earlier and is still running belongs to today.
        let grouped = Dictionary(grouping: items) { item in
            calendar.startOfDay(for: max(item.reservation.startAt, now))
        }
        return grouped.keys.sorted().map { BookingDay(day: $0, items: grouped[$0] ?? []) }
    }

    /// The reservation for this car that the new range would overlap, if any.
    static func conflict(for draft: Reservation, in existing: [Reservation]) -> Reservation? {
        existing
            .filter { $0.id != draft.id && ReservationRules.overlaps($0, draft) }
            .min { $0.startAt < $1.startAt }
    }
}
