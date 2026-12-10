import Foundation

/// One reservation, ready to show in the Bookings list.
struct BookingItem: Identifiable, Hashable, Sendable {
    let reservation: Reservation
    let carName: String
    let memberName: String
    let isMine: Bool
    /// True while the reservation's time range includes now.
    let isNow: Bool

    var id: String { reservation.id }
}

/// All bookings that start on one calendar day.
struct BookingDay: Identifiable, Hashable, Sendable {
    /// Start of the day in the person's time zone.
    let day: Date
    let items: [BookingItem]

    var id: Date { day }
}
