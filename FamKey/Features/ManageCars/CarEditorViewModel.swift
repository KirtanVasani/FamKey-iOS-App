import Foundation
import Observation

/// Add or edit a car and its keys (admins only).
@Observable
@MainActor
final class CarEditorViewModel: Identifiable {
    let id = UUID()
    var name: String
    var plate: String
    var isInService: Bool
    var keys: [KeyDraft]
    private(set) var isSaving = false
    private(set) var didSave = false
    var alert: AlertMessage?

    let places: [String]
    private let householdID: String
    private let existing: Car?
    private let existingKeys: [CarKey]
    private let services: AppServices

    init(householdID: String, existing: Car?, existingKeys: [CarKey], services: AppServices, places: [String] = KeyPlaces.presets) {
        self.householdID = householdID
        self.existing = existing
        self.existingKeys = existingKeys
        self.services = services
        self.places = places
        name = existing?.name ?? ""
        plate = existing?.plate ?? ""
        isInService = existing?.status == .inService
        if existing == nil {
            keys = [KeyDraft(id: UUID().uuidString, label: "Main key", startingPlace: places.first ?? "", isNew: true)]
        } else {
            keys = existingKeys
                .sorted { $0.label.localizedStandardCompare($1.label) == .orderedAscending }
                .map { KeyDraft(id: $0.id, label: $0.label, startingPlace: $0.holder.placeName ?? "", isNew: false) }
        }
    }

    var isNew: Bool { existing == nil }
    var title: String { isNew ? "New Car" : "Edit Car" }

    var canSave: Bool {
        !trimmed(name).isEmpty && keys.allSatisfy { !trimmed($0.label).isEmpty } && !isSaving
    }

    func addKey() {
        let label = keys.isEmpty ? "Main key" : (keys.count == 1 ? "Spare key" : "Key \(keys.count + 1)")
        keys.append(KeyDraft(id: UUID().uuidString, label: label, startingPlace: places.first ?? "", isNew: true))
    }

    func removeKeys(at offsets: IndexSet) {
        keys.remove(atOffsets: offsets)
    }

    func save() async {
        guard canSave else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            if let existing {
                try await update(existing)
            } else {
                try await create()
            }
            didSave = true
        } catch {
            alert = AlertMessage(title: "Couldn't save the car", error: error)
        }
    }

    private func create() async throws {
        let carID = UUID().uuidString
        let car = Car(
            id: carID,
            householdId: householdID,
            name: trimmed(name),
            plate: trimmed(plate).uppercased(),
            photoURL: nil,
            status: isInService ? .inService : .available
        )
        let newKeys = keys.map { CarKey(id: $0.id, carId: carID, label: trimmed($0.label), holder: .place($0.startingPlace)) }
        try await services.cars.addCar(car, keys: newKeys)
    }

    private func update(_ existing: Car) async throws {
        var car = existing
        car.name = trimmed(name)
        car.plate = trimmed(plate).uppercased()
        if isInService {
            car.status = .inService
        } else if car.status == .inService {
            car.status = .available
        }
        try await services.cars.updateCar(car)

        let keptIDs = Set(keys.map(\.id))
        for removed in existingKeys where !keptIDs.contains(removed.id) {
            try await services.keys.deleteKey(id: removed.id, in: householdID)
        }
        for draft in keys {
            if draft.isNew {
                try await services.keys.addKey(CarKey(id: draft.id, carId: car.id, label: trimmed(draft.label), holder: .place(draft.startingPlace)), in: householdID)
            } else if var key = existingKeys.first(where: { $0.id == draft.id }), key.label != trimmed(draft.label) {
                key.label = trimmed(draft.label)
                try await services.keys.updateKey(key, in: householdID)
            }
        }
    }

    private func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
