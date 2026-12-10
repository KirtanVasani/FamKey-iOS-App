import Foundation

extension CarSummary {
    /// The short line under a car's name, for example "Mom · since 10:20" or "Ready to go".
    var statusLine: String {
        switch status {
        case .available:
            return "Ready to go"
        case .inUse:
            let who = driverName ?? "Someone"
            guard let trip = activeTrip else { return "\(who) has it" }
            return "\(who) · since \(trip.startedAt.formatted(date: .omitted, time: .shortened))"
        case .reserved:
            return "Reserved"
        case .inService:
            return "In service"
        }
    }

    /// Where the first key is, the most useful single answer to "where's the key?".
    var mainKeyText: String {
        keys.first?.holderName ?? "No keys added"
    }
}
