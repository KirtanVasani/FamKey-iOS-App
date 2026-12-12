import Foundation
import Observation

/// Admin screen: the family's key places, and the list of cars. Editing a car happens in `CarEditorViewModel`.
@Observable
@MainActor
final class ManageCarsViewModel {
    private(set) var cars: [Car] = []
    private(set) var keys: [CarKey] = []
    private(set) var members: [Member] = []
    /// Where this family keeps keys, in their order.
    private(set) var places: [String] = []
    private(set) var isLoading = true
    private(set) var loadError: String?
    var alert: AlertMessage?
    var editor: CarEditorViewModel?

    let householdID: String
    let member: Member
    private let services: AppServices

    init(householdID: String, member: Member, services: AppServices) {
        self.householdID = householdID
        self.member = member
        self.services = services
    }

    func observe() async {
        let services = services
        let householdID = householdID
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                do {
                    for try await value in services.cars.cars(in: householdID) {
                        await self.apply(cars: value)
                    }
                } catch { await self.fail(error) }
            }
            group.addTask {
                do {
                    for try await value in services.keys.keys(in: householdID) {
                        await self.apply(keys: value)
                    }
                } catch { await self.fail(error) }
            }
            group.addTask {
                do {
                    for try await value in services.households.household(id: householdID) {
                        await self.apply(places: value.keyPlaces)
                    }
                } catch { await self.fail(error) }
            }
            group.addTask {
                do {
                    for try await value in services.households.members(in: householdID) {
                        await self.apply(members: value)
                    }
                } catch {}
            }
        }
    }

    func keyCount(for car: Car) -> Int {
        keys.filter { $0.carId == car.id }.count
    }

    /// How many keys sit at a place right now, shown next to it.
    func keyCount(at place: String) -> Int {
        keys.filter { $0.holder.placeName == place }.count
    }

    /// The family's places plus any place a key already sits at (for example from before places could be edited).
    private var pickerPlaces: [String] {
        KeyPlaces.all(saved: places, keys: keys)
    }

    func addTapped() {
        editor = CarEditorViewModel(householdID: householdID, existing: nil, existingKeys: [], services: services, places: pickerPlaces)
    }

    func editTapped(_ car: Car) {
        let members = members
        editor = CarEditorViewModel(
            householdID: householdID,
            existing: car,
            existingKeys: keys.filter { $0.carId == car.id },
            services: services,
            places: pickerPlaces,
            describe: { holder in
                switch holder {
                case .place(let name): return name
                case .member(let id): return "With \(members.first { $0.id == id }?.displayName ?? "a family member")"
                }
            }
        )
    }

    // MARK: Key places

    func addPlace(_ name: String) async {
        guard let place = KeyPlaces.cleaned(name, existing: places) else {
            if let problem = KeyPlaces.problem(with: name, existing: places) {
                alert = AlertMessage(title: "Couldn't add the place", message: problem)
            }
            return
        }
        await savePlaces(places + [place])
    }

    /// Renames a place and moves every key that sits there to the new name, so nothing is left behind.
    func renamePlace(_ old: String, to newName: String) async {
        let others = places.filter { $0 != old }
        guard let renamed = KeyPlaces.cleaned(newName, existing: others) else {
            if let problem = KeyPlaces.problem(with: newName, existing: others) {
                alert = AlertMessage(title: "Couldn't rename the place", message: problem)
            }
            return
        }
        guard renamed != old else { return }
        await savePlaces(places.map { $0 == old ? renamed : $0 })
        guard places.contains(renamed) else { return }
        do {
            for var key in keys where key.holder.placeName == old {
                key.holder = .place(renamed)
                try await services.keys.updateKey(key, in: householdID)
            }
        } catch {
            alert = AlertMessage(title: "Some keys still show \u{201C}\(old)\u{201D}", error: error)
        }
    }

    /// Keys already at a removed place stay there and still show it, until someone moves them.
    func removePlace(_ place: String) async {
        await savePlaces(places.filter { $0 != place })
    }

    func movePlaces(from source: IndexSet, to destination: Int) async {
        var updated = places
        updated.move(fromOffsets: source, toOffset: destination)
        await savePlaces(updated)
    }

    private func savePlaces(_ updated: [String]) async {
        let previous = places
        places = updated
        do {
            try await services.households.updateKeyPlaces(updated, in: householdID)
        } catch {
            places = previous
            alert = AlertMessage(title: "Couldn't save key places", error: error)
        }
    }

    func delete(_ car: Car) async {
        guard member.isAdmin else {
            alert = AlertMessage(title: "Couldn't remove \(car.name)", error: FamKeyError.notAdmin)
            return
        }
        do {
            try await services.cars.deleteCar(id: car.id, in: householdID)
        } catch {
            alert = AlertMessage(title: "Couldn't remove \(car.name)", error: error)
        }
    }

    private func apply(cars: [Car]) {
        self.cars = cars.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        isLoading = false
    }

    private func apply(keys: [CarKey]) {
        self.keys = keys
    }

    private func apply(places: [String]) {
        self.places = places
    }

    private func apply(members: [Member]) {
        self.members = members
    }

    private func fail(_ error: Error) {
        isLoading = false
        loadError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }
}
