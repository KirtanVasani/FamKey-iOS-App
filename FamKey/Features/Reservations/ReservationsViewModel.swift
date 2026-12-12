import Foundation
import Observation

/// Upcoming reservations for every car in the family, live.
@Observable
@MainActor
final class ReservationsViewModel {
    private(set) var cars: [Car] = []
    private(set) var members: [Member] = []
    private(set) var isLoading = true
    private(set) var loadError: String?
    /// Filters the list to one day. nil shows everything upcoming.
    var selectedDay: Date?
    var alert: AlertMessage?
    var reserveForm: ReserveViewModel?

    let member: Member
    let householdID: String
    private let services: AppServices
    private let calendar: Calendar
    private let now: () -> Date

    private var reservationsByCar: [String: [Reservation]] = [:]
    /// One listener per car, because reservations are stored per car.
    private var carListeners: [String: Task<Void, Never>] = [:]

    init(member: Member, householdID: String, services: AppServices, calendar: Calendar = .current, now: @escaping () -> Date = Date.init) {
        self.member = member
        self.householdID = householdID
        self.services = services
        self.calendar = calendar
        self.now = now
    }

    /// Today and the next six days, for the strip at the top.
    var days: [Date] {
        let today = calendar.startOfDay(for: now())
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
    }

    var agenda: [BookingDay] {
        let all = BookingAgenda.build(
            reservations: reservationsByCar.values.flatMap { $0 },
            cars: cars,
            members: members,
            currentMemberID: member.id,
            now: now(),
            calendar: calendar
        )
        guard let selectedDay else { return all }
        return all.filter { calendar.isDate($0.day, inSameDayAs: selectedDay) }
    }

    func hasBookings(on day: Date) -> Bool {
        reservationsByCar.values.contains { list in
            list.contains { $0.endAt > now() && calendar.isDate(max($0.startAt, now()), inSameDayAs: day) }
        }
    }

    func isToday(_ day: Date) -> Bool { calendar.isDateInToday(day) }

    func select(_ day: Date) {
        if let selectedDay, calendar.isDate(selectedDay, inSameDayAs: day) {
            self.selectedDay = nil
        } else {
            selectedDay = day
        }
    }

    func isSelected(_ day: Date) -> Bool {
        selectedDay.map { calendar.isDate($0, inSameDayAs: day) } ?? false
    }

    /// Admins can cancel anyone's booking; members only their own.
    func canCancel(_ item: BookingItem) -> Bool {
        item.isMine || member.isAdmin
    }

    func newBookingTapped() {
        reserveForm = ReserveViewModel(cars: cars, members: members, member: member, householdID: householdID, services: services)
    }

    func cancel(_ item: BookingItem) async {
        guard canCancel(item) else { return }
        do {
            try await services.reservations.cancelReservation(id: item.id, in: householdID)
        } catch {
            alert = AlertMessage(title: "Couldn't cancel the reservation", error: error)
        }
    }

    /// Listens to cars, members and every car's reservations until the calling task is cancelled.
    func observe() async {
        loadError = nil
        let services = services
        let householdID = householdID
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                do { for try await value in services.cars.cars(in: householdID) { await self.apply(cars: value) } }
                catch { await self.fail(error) }
            }
            group.addTask {
                do { for try await value in services.households.members(in: householdID) { await self.apply(members: value) } }
                catch { await self.fail(error) }
            }
        }
        carListeners.values.forEach { $0.cancel() }
        carListeners = [:]
    }

    // MARK: Private

    private func apply(cars: [Car]) {
        self.cars = cars.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        isLoading = false
        let ids = Set(cars.map(\.id))
        for (id, task) in carListeners where !ids.contains(id) {
            task.cancel()
            carListeners[id] = nil
            reservationsByCar[id] = nil
        }
        for id in ids where carListeners[id] == nil {
            carListeners[id] = Task { [services, householdID] in
                do {
                    for try await value in services.reservations.reservations(forCar: id, in: householdID) {
                        self.reservationsByCar[id] = value
                    }
                } catch {
                    self.fail(error)
                }
            }
        }
    }

    private func apply(members: [Member]) { self.members = members }

    private func fail(_ error: Error) {
        isLoading = false
        loadError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }
}
