import Foundation

/// What sort of vehicle it is. Anything with a key can be added, not only cars.
enum VehicleKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case car
    case scooter
    case motorcycle
    case bicycle
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .car: "Car"
        case .scooter: "Scooter"
        case .motorcycle: "Motorcycle"
        case .bicycle: "Bicycle"
        case .other: "Other"
        }
    }

    var symbol: String {
        switch self {
        case .car: "car.side.fill"
        case .scooter: "moped"
        case .motorcycle: "motorcycle"
        case .bicycle: "bicycle"
        case .other: "key.fill"
        }
    }

    /// Placeholder examples so the company and model fields make sense for each type.
    var examples: (company: String, model: String) {
        switch self {
        case .car: ("Hyundai", "Creta")
        case .scooter: ("Honda", "Activa 6G")
        case .motorcycle: ("Royal Enfield", "Classic 350")
        case .bicycle: ("Hero", "Sprint")
        case .other: ("Company", "Model")
        }
    }
}
