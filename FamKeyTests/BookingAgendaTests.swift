import Foundation
import Testing
@testable import FamKey

struct BookingAgendaTests {
    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }

    private let cars = [
        Car(id: "car", householdId: "h", name: "City", plate: "", photoURL: nil, status: .available),
        Car(id: "other", householdId: "h", name: "Swift", plate: "", photoURL: nil, status: .available),
    ]
    private let members = [
        Member(id: "m", householdId: "h", displayName: "Mom", role: .member),
        Member(id: "me", householdId: "h", displayName: "Dad", role: .admin),
    ]

    private func build(_ reservations: [Reservation], now: Date = TestData.start) -> [BookingDay] {
        BookingAgenda.build(reservations: reservations, cars: cars, members: members, currentMemberID: "me", now: now, calendar: utc)
    }

    @Test func pastBookingsAreHidden() {
        let days = build([TestData.reservation("old", from: -5, to: -1)])
        #expect(days.isEmpty)
    }

    @Test func runningBookingIsMarkedNow() throws {
        let day = try #require(build([TestData.reservation("a", from: -1, to: 2)]).first)
        #expect(day.items.first?.isNow == true)
        #expect(day.items.first?.memberName == "Mom")
    }

    @Test func bookingsAreGroupedByDayInOrder() {
        let days = build([
            TestData.reservation("later", from: 30, to: 32),
            TestData.reservation("soon", from: 1, to: 2),
            TestData.reservation("also-soon", car: "other", from: 3, to: 4),
        ])
        #expect(days.flatMap { $0.items.map(\.id) } == ["soon", "also-soon", "later"])
        #expect(days.count >= 2)
    }

    @Test func bookingsForRemovedCarsAreHidden() {
        #expect(build([TestData.reservation("gone", car: "removed", from: 1, to: 2)]).isEmpty)
    }

    @Test func conflictFindsTheOverlappingBooking() {
        let existing = [TestData.reservation("a", from: 9, to: 12), TestData.reservation("b", from: 14, to: 16)]
        let draft = TestData.reservation("new", from: 11, to: 15)
        #expect(BookingAgenda.conflict(for: draft, in: existing)?.id == "a")
        #expect(BookingAgenda.conflict(for: TestData.reservation("new", from: 12, to: 14), in: existing) == nil)
    }
}
