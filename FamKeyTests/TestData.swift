import Foundation
@testable import FamKey

enum TestData {
    static let start = Date(timeIntervalSince1970: 1_800_000_000)

    static func reservation(_ id: String, car: String = "car", from startHour: Double, to endHour: Double) -> Reservation {
        Reservation(
            id: id, carId: car, memberId: "m",
            startAt: start.addingTimeInterval(startHour * 3600),
            endAt: start.addingTimeInterval(endHour * 3600),
            note: ""
        )
    }

    static func backend() -> InMemoryBackend {
        InMemoryBackend(state: DemoData.state(now: start), fileURL: nil, now: { start })
    }
}

/// Waits (briefly) until a condition is true, for ViewModels fed by async streams.
@MainActor
func waitUntil(timeout: Duration = .seconds(2), _ condition: () -> Bool) async -> Bool {
    let clock = ContinuousClock()
    let deadline = clock.now + timeout
    while !condition() {
        if clock.now > deadline { return false }
        try? await Task.sleep(for: .milliseconds(10))
    }
    return true
}
