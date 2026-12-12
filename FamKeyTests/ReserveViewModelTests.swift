import Foundation
import Testing
@testable import FamKey

@MainActor
struct ReserveViewModelTests {
    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }

    /// 2027-01-15 08:00 UTC, so "today" has room for bookings later in the day.
    private let now = TestData.start

    private func time(_ hour: Int, on day: Date) -> Date {
        utc.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? day
    }

    private func makeViewModel(existing: [Reservation]) -> (ReserveViewModel, InMemoryBackend, Task<Void, Never>) {
        let fixed = now
        var state = DemoData.state(now: fixed)
        state.reservations = existing
        let backend = InMemoryBackend(state: state, fileURL: nil, now: { fixed })
        let model = ReserveViewModel(
            cars: state.cars, members: state.members, member: DemoData.dad,
            householdID: DemoData.householdID, services: .local(backend),
            carID: "car-city", calendar: utc, now: { fixed }
        )
        let task = Task { await model.observeReservations() }
        return (model, backend, task)
    }

    @Test func overlapBlocksSavingAndNamesWhoBooked() async {
        let day = utc.startOfDay(for: now).addingTimeInterval(86_400)
        let existing = Reservation(id: "r1", carId: "car-city", memberId: DemoData.mom.id,
                                   startAt: time(18, on: day), endAt: time(21, on: day), note: "")
        let (model, _, task) = makeViewModel(existing: [existing])
        defer { task.cancel() }
        #expect(await waitUntil { !model.existing.isEmpty })

        model.dayChoice = .tomorrow
        model.startTime = time(17, on: day)
        model.endTime = time(20, on: day)

        #expect(model.conflict?.id == "r1")
        #expect(model.conflictText?.contains("Mom's reservation") == true)
        #expect(!model.canSave)

        model.endTime = time(18, on: day)
        #expect(model.conflict == nil)
        #expect(model.canSave)
    }

    @Test func savingWritesTheReservation() async throws {
        let day = utc.startOfDay(for: now).addingTimeInterval(86_400)
        let (model, backend, task) = makeViewModel(existing: [])
        defer { task.cancel() }
        model.dayChoice = .tomorrow
        model.startTime = time(9, on: day)
        model.endTime = time(11, on: day)

        await model.save()

        #expect(model.didSave)
        let saved = await backend.snapshot().reservations
        #expect(saved.count == 1)
        #expect(saved.first?.startAt == time(9, on: day))
    }

    @Test func endBeforeStartRunsPastMidnight() {
        let day = utc.startOfDay(for: now).addingTimeInterval(86_400)
        let (model, _, task) = makeViewModel(existing: [])
        defer { task.cancel() }
        model.dayChoice = .tomorrow
        model.startTime = time(22, on: day)
        model.endTime = time(2, on: day)
        #expect(model.endsNextDay)
        #expect(model.endAt == time(2, on: day).addingTimeInterval(86_400))
    }
}
