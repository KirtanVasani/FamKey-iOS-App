import Foundation
import Observation

/// Admin list of cars, with delete. Editing happens in `CarEditorViewModel`.
@Observable
@MainActor
final class ManageCarsViewModel {
    private(set) var cars: [Car] = []
    private(set) var keys: [CarKey] = []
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
        }
    }

    func keyCount(for car: Car) -> Int {
        keys.filter { $0.carId == car.id }.count
    }

    func addTapped() {
        editor = CarEditorViewModel(householdID: householdID, existing: nil, existingKeys: [], services: services)
    }

    func editTapped(_ car: Car) {
        editor = CarEditorViewModel(
            householdID: householdID,
            existing: car,
            existingKeys: keys.filter { $0.carId == car.id },
            services: services
        )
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

    private func fail(_ error: Error) {
        isLoading = false
        loadError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }
}
