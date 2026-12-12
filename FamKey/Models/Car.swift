import Foundation

/// A family vehicle: a car, scooter, motorcycle or anything else with a key.
/// Still called `Car` in code (and "cars" in Firestore) so existing data keeps working.
struct Car: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let householdId: String
    /// What everyone sees: the nickname if there is one, otherwise "Company Model".
    var name: String
    var plate: String
    var photoURL: URL?
    var status: CarStatus
    var kind: VehicleKind = .car
    /// Company, e.g. "Honda". Empty for vehicles added before this field existed.
    var make: String = ""
    var model: String = ""
    /// Optional, e.g. "Dad's Activa".
    var nickname: String = ""

    /// "Honda Activa 6G", or "Dad's Activa" when a nickname is set.
    static func displayName(make: String, model: String, nickname: String) -> String {
        let nick = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        if !nick.isEmpty { return nick }
        return [make, model]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    /// "Honda Activa 6G" under a nickname; nil when the name already says it.
    var makeAndModel: String? {
        let full = Car.displayName(make: make, model: model, nickname: "")
        return full.isEmpty || full == name ? nil : full
    }
}
