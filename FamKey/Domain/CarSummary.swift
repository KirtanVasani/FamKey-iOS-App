import Foundation

/// Everything the home list needs to show about one car, joined from cars, keys, trips and members.
struct CarSummary: Identifiable, Hashable, Sendable {
    let car: Car
    let status: CarStatus
    let activeTrip: Trip?
    let driver: Member?
    /// "You" when the current person is driving, otherwise the driver's name.
    let driverName: String?
    let keys: [KeyLocation]

    var id: String { car.id }

    func isDriven(by memberID: String) -> Bool {
        activeTrip?.memberId == memberID
    }

    func action(for memberID: String) -> CarAction {
        if isDriven(by: memberID) { return .giveBack }
        switch status {
        case .inUse:
            return .unavailable("In use by \(driverName ?? "someone")")
        case .inService:
            return .unavailable("In service")
        case .available, .reserved:
            return .take
        }
    }

    /// Keys a person could pick up when taking the car (keys on a hook, or already with them).
    func keysYouCanTake(memberID: String) -> [KeyLocation] {
        keys.filter { $0.isAtPlace || $0.isHeld(by: memberID) }
    }

    /// One line for the list, for example "7th floor hook · With Mom" or "10th floor hook (2)".
    var keyLocationText: String {
        guard !keys.isEmpty else { return "No keys added" }
        var counts: [String: Int] = [:]
        var order: [String] = []
        for key in keys {
            if counts[key.holderName] == nil { order.append(key.holderName) }
            counts[key.holderName, default: 0] += 1
        }
        return order
            .map { name in
                let count = counts[name] ?? 1
                return count > 1 ? "\(name) (\(count))" : name
            }
            .joined(separator: " · ")
    }
}
