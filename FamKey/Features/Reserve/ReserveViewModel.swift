import Foundation
import Observation

/// Book a car for a time range. Shows an overlap before saving; the backend checks again atomically.
@Observable
@MainActor
final class ReserveViewModel: Identifiable {
    enum DayChoice: String, CaseIterable, Identifiable {
        case today, tomorrow, other

        var id: String { rawValue }
        var title: String {
            switch self {
            case .today: return "Today"
            case .tomorrow: return "Tomorrow"
            case .other: return "Pick date"
            }
        }
    }

    /// A piece of the day's timeline, as fractions of 24 hours.
    struct Segment: Identifiable, Hashable {
        let id: String
        let start: Double
        let end: Double
    }

    let id = UUID()
    let cars: [Car]
    var selectedCarID: String
    var dayChoice: DayChoice = .today {
        didSet { applyDayChoice() }
    }
    /// Start of the chosen day, in the person's time zone.
    var day: Date
    var startTime: Date
    var endTime: Date
    var note = ""
    private(set) var existing: [Reservation] = []
    private(set) var isSaving = false
    private(set) var didSave = false
    var alert: AlertMessage?

    static let notePresets = ["Office", "Errand", "School run", "Trip"]

    private let draftID = UUID().uuidString
    private let members: [Member]
    private let member: Member
    private let householdID: String
    private let services: AppServices
    private let calendar: Calendar
    private let now: () -> Date

    init(
        cars: [Car],
        members: [Member],
        member: Member,
        householdID: String,
        services: AppServices,
        carID: String? = nil,
        calendar: Calendar = .current,
        now: @escaping () -> Date = Date.init
    ) {
        self.cars = cars
        self.members = members
        self.member = member
        self.householdID = householdID
        self.services = services
        self.calendar = calendar
        self.now = now
        selectedCarID = carID ?? cars.first(where: { $0.status != .inService })?.id ?? cars.first?.id ?? ""

        let current = now()
        day = calendar.startOfDay(for: current)
        // Default: the next full hour, for two hours.
        let nextHour = calendar.nextDate(after: current, matching: DateComponents(minute: 0), matchingPolicy: .nextTime) ?? current
        startTime = nextHour
        endTime = nextHour.addingTimeInterval(2 * 3600)
    }

    var selectedCar: Car? { cars.first { $0.id == selectedCarID } }

    var startAt: Date { combine(day, startTime) }

    /// An end time at or before the start time means the booking runs past midnight.
    var endAt: Date {
        let end = combine(day, endTime)
        return end > startAt ? end : calendar.date(byAdding: .day, value: 1, to: end) ?? end
    }

    var endsNextDay: Bool { !calendar.isDate(startAt, inSameDayAs: endAt) }

    var conflict: Reservation? {
        BookingAgenda.conflict(for: draft, in: existing)
    }

    var conflictText: String? {
        guard let conflict else { return nil }
        let who = conflict.memberId == member.id
            ? "your"
            : "\(members.first { $0.id == conflict.memberId }?.displayName ?? "someone")'s"
        let range = "\(conflict.startAt.formatted(date: .omitted, time: .shortened)) – \(conflict.endAt.formatted(date: .omitted, time: .shortened))"
        return "Overlaps \(who) reservation, \(range). Pick another time or vehicle."
    }

    var isInPast: Bool { endAt <= now() }

    var canSave: Bool {
        !selectedCarID.isEmpty && conflict == nil && !isInPast && !isSaving && selectedCar?.status != .inService
    }

    var saveTitle: String { "Reserve \(selectedCar?.name ?? "vehicle")" }

    /// Bookings for the chosen car on the chosen day, for the timeline bar.
    var bookedSegments: [Segment] {
        existing.compactMap { segment(id: $0.id, from: $0.startAt, to: $0.endAt) }
    }

    var draftSegment: Segment? {
        segment(id: draftID, from: startAt, to: endAt)
    }

    func toggleNote(_ preset: String) {
        note = note == preset ? "" : preset
    }

    /// Listens to the chosen car's reservations. Call again when the car changes.
    func observeReservations() async {
        existing = []
        do {
            for try await value in services.reservations.reservations(forCar: selectedCarID, in: householdID) {
                existing = value
            }
        } catch {
            // The save itself still checks for overlaps, so a failed listener only hides the warning.
            existing = []
        }
    }

    func save() async {
        guard canSave else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            try ReservationRules.validate(draft, against: existing)
            try await services.reservations.reserve(draft, in: householdID)
            didSave = true
        } catch {
            alert = AlertMessage(title: "Couldn't reserve \(selectedCar?.name ?? "the vehicle")", error: error)
        }
    }

    // MARK: Private

    private var draft: Reservation {
        Reservation(
            id: draftID,
            carId: selectedCarID,
            memberId: member.id,
            startAt: startAt,
            endAt: endAt,
            note: note
        )
    }

    private func applyDayChoice() {
        let today = calendar.startOfDay(for: now())
        switch dayChoice {
        case .today: day = today
        case .tomorrow: day = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        case .other: break
        }
    }

    private func combine(_ day: Date, _ time: Date) -> Date {
        let parts = calendar.dateComponents([.hour, .minute], from: time)
        return calendar.date(bySettingHour: parts.hour ?? 0, minute: parts.minute ?? 0, second: 0, of: day) ?? day
    }

    private func segment(id: String, from start: Date, to end: Date) -> Segment? {
        let dayStart = day
        guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart),
              start < dayEnd, end > dayStart else { return nil }
        let length = dayEnd.timeIntervalSince(dayStart)
        let from = max(start, dayStart).timeIntervalSince(dayStart) / length
        let to = min(end, dayEnd).timeIntervalSince(dayStart) / length
        return Segment(id: id, start: from, end: to)
    }
}
