import Foundation
import Observation

/// Add or edit a vehicle and its keys (admins only).
@Observable
@MainActor
final class CarEditorViewModel: Identifiable {
    let id = UUID()
    var kind: VehicleKind
    /// Company, e.g. "Honda".
    var make: String
    var model: String
    /// Optional; shown instead of "Company Model" when set.
    var nickname: String
    var plate: String
    var isInService: Bool
    var keys: [KeyDraft]
    /// The family's key places. A new one can be added right from the key picker.
    private(set) var places: [String]
    private(set) var isSaving = false
    private(set) var didSave = false
    var alert: AlertMessage?

    private let householdID: String
    private let existing: Car?
    private let existingKeys: [CarKey]
    private let services: AppServices

    init(
        householdID: String,
        existing: Car?,
        existingKeys: [CarKey],
        services: AppServices,
        places: [String],
        describe: (KeyHolder) -> String = { $0.placeName ?? "With a family member" }
    ) {
        self.householdID = householdID
        self.existing = existing
        self.existingKeys = existingKeys
        self.services = services
        self.places = places
        kind = existing?.kind ?? .car
        make = existing?.make ?? ""
        model = existing?.model ?? ""
        // Vehicles added before company and model existed keep their old name as the nickname.
        if let existing, existing.make.isEmpty, existing.model.isEmpty {
            nickname = existing.name
        } else {
            nickname = existing?.nickname ?? ""
        }
        plate = existing?.plate ?? ""
        isInService = existing?.status == .inService
        if existing == nil {
            keys = [KeyDraft(id: UUID().uuidString, kind: .main, place: places.first ?? "", currentLocation: nil, isNew: true)]
        } else {
            keys = existingKeys
                .sorted { $0.label.localizedStandardCompare($1.label) == .orderedAscending }
                .map { KeyDraft(id: $0.id, kind: KeyKind(label: $0.label), place: "", currentLocation: describe($0.holder), isNew: false) }
        }
    }

    var isNew: Bool { existing == nil }
    var title: String { isNew ? "New Vehicle" : "Edit Vehicle" }

    /// What the family will see, e.g. "Honda Activa 6G".
    var displayName: String {
        Car.displayName(make: make, model: model, nickname: nickname)
    }

    /// "Key 1", "Key 2": stable headings while the kind can still change.
    func heading(for key: KeyDraft) -> String {
        "Key \((keys.firstIndex(of: key) ?? 0) + 1)"
    }

    /// Every new key needs a place to start at.
    var missingPlace: Bool { keys.contains { $0.isNew && $0.place.isEmpty } }

    var canSave: Bool {
        !trimmed(make).isEmpty && !trimmed(model).isEmpty && !keys.isEmpty && !missingPlace && !isSaving
    }

    func addKey() {
        // The first key is usually the main one; later ones are spares.
        let kind: KeyKind = keys.contains { $0.kind == .main } ? .spare : .main
        let place = keys.last(where: \.isNew)?.place ?? places.first ?? ""
        keys.append(KeyDraft(id: UUID().uuidString, kind: kind, place: place, currentLocation: nil, isNew: true))
    }

    func removeKey(_ key: KeyDraft) {
        keys.removeAll { $0.id == key.id }
    }

    /// Adds a place to the family's list and puts this key there.
    func addPlace(_ name: String, for keyID: String) async {
        guard let place = KeyPlaces.cleaned(name, existing: places) else {
            if let problem = KeyPlaces.problem(with: name, existing: places) {
                alert = AlertMessage(title: "Couldn't add the place", message: problem)
            }
            return
        }
        do {
            try await services.households.updateKeyPlaces(places + [place], in: householdID)
            places.append(place)
            if let index = keys.firstIndex(where: { $0.id == keyID }) { keys[index].place = place }
        } catch {
            alert = AlertMessage(title: "Couldn't add the place", error: error)
        }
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
            alert = AlertMessage(title: "Couldn't save the vehicle", error: error)
        }
    }

    /// Removes the car with its keys and reservations, then closes the editor.
    func deleteCar() async {
        guard let existing else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            try await services.cars.deleteCar(id: existing.id, in: householdID)
            didSave = true
        } catch {
            alert = AlertMessage(title: "Couldn't remove \(existing.name)", error: error)
        }
    }

    private var labels: [String: String] {
        Dictionary(uniqueKeysWithValues: zip(keys.map(\.id), KeyKind.labels(for: keys.map(\.kind))))
    }

    private func create() async throws {
        let carID = UUID().uuidString
        let car = Car(
            id: carID,
            householdId: householdID,
            name: displayName,
            plate: trimmed(plate).uppercased(),
            photoURL: nil,
            status: isInService ? .inService : .available,
            kind: kind,
            make: trimmed(make),
            model: trimmed(model),
            nickname: trimmed(nickname)
        )
        let labels = labels
        let newKeys = keys.map { CarKey(id: $0.id, carId: carID, label: labels[$0.id] ?? $0.kind.title, holder: .place($0.place)) }
        try await services.cars.addCar(car, keys: newKeys)
    }

    private func update(_ existing: Car) async throws {
        var car = existing
        car.name = displayName
        car.kind = kind
        car.make = trimmed(make)
        car.model = trimmed(model)
        car.nickname = trimmed(nickname)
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
        let labels = labels
        for draft in keys {
            let label = labels[draft.id] ?? draft.kind.title
            if draft.isNew {
                try await services.keys.addKey(CarKey(id: draft.id, carId: car.id, label: label, holder: .place(draft.place)), in: householdID)
            } else if var key = existingKeys.first(where: { $0.id == draft.id }), key.label != label {
                key.label = label
                try await services.keys.updateKey(key, in: householdID)
            }
        }
    }

    private func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
