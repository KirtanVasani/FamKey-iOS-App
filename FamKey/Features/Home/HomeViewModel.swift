import Foundation
import Observation

/// Drives the car list and car detail screens: live data plus take, return and hand-off actions.
@Observable
@MainActor
final class HomeViewModel {
    private(set) var summaries: [CarSummary] = []
    private(set) var members: [Member] = []
    private(set) var isLoading = true
    private(set) var loadError: String?
    private(set) var busyCarIDs: Set<String> = []
    /// Bumped after each successful action so the view can play a success haptic.
    private(set) var successCount = 0

    var alert: AlertMessage?
    var returningCar: CarSummary?
    var keyChoiceCar: CarSummary?
    var handOffKey: KeyLocation?

    let member: Member
    let householdID: String
    let keyPlaces: [String]
    private let services: AppServices

    private var cars: [Car]?
    private var keys: [CarKey] = []
    private var trips: [Trip] = []

    init(member: Member, householdID: String, services: AppServices, keyPlaces: [String] = KeyPlaces.presets) {
        self.member = member
        self.householdID = householdID
        self.services = services
        self.keyPlaces = keyPlaces
    }

    // MARK: Live data

    /// Listens to cars, keys, trips and members until the calling task is cancelled.
    func observe() async {
        loadError = nil
        let services = services
        let householdID = householdID
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                do { for try await value in services.cars.cars(in: householdID) { await self.apply(cars: value) } }
                catch { await self.fail(error) }
            }
            group.addTask {
                do { for try await value in services.keys.keys(in: householdID) { await self.apply(keys: value) } }
                catch { await self.fail(error) }
            }
            group.addTask {
                do { for try await value in services.trips.activeTrips(in: householdID) { await self.apply(trips: value) } }
                catch { await self.fail(error) }
            }
            group.addTask {
                do { for try await value in services.households.members(in: householdID) { await self.apply(members: value) } }
                catch { await self.fail(error) }
            }
        }
    }

    func summary(for carID: String) -> CarSummary? {
        summaries.first { $0.id == carID }
    }

    /// How many cars have this status right now, for the counts at the top of the Garage.
    func count(of status: CarStatus) -> Int {
        summaries.filter { $0.status == status }.count
    }

    /// Every key grouped by where it is, for the Keys tab.
    var keyGroups: [KeyGroup] {
        KeyGroupBuilder.build(summaries: summaries, members: members, currentMemberID: member.id)
    }

    /// The car this person is driving right now, if any.
    func carDriven(by memberID: String) -> CarSummary? {
        summaries.first { $0.isDriven(by: memberID) }
    }

    /// A fresh reservation form, starting on this car.
    func reserveViewModel(carID: String?) -> ReserveViewModel {
        ReserveViewModel(
            cars: summaries.map(\.car),
            members: members,
            member: member,
            householdID: householdID,
            services: services,
            carID: carID
        )
    }

    func action(for summary: CarSummary) -> CarAction {
        summary.action(for: member.id)
    }

    func canHandOff(_ key: KeyLocation) -> Bool {
        KeyRules.canHandOff(key.key, by: member)
    }

    /// People a key can be given to (everyone except whoever has it now).
    func handOffRecipients(for key: KeyLocation) -> [Member] {
        let others = members.filter { $0.id != key.key.holder.memberID }
        // You first, then everyone else in name order.
        return others.filter { $0.id == member.id } + others.filter { $0.id != member.id }
    }

    /// Everyone except the current person, for "I gave the key to…" when returning a car.
    var otherMembers: [Member] {
        members.filter { $0.id != member.id }
    }

    /// Places a key can be left at (except where it already is).
    func handOffPlaces(for key: KeyLocation) -> [String] {
        keyPlaces.filter { $0 != key.key.holder.placeName }
    }

    func handOffEndsTrip(_ key: KeyLocation) -> Bool {
        summary(for: key.key.carId)?.isDriven(by: member.id) ?? false
    }

    // MARK: Actions

    /// One tap: takes the car right away, unless keys sit in different places and the person must pick one.
    func takeTapped(_ summary: CarSummary) {
        let choices = summary.keysYouCanTake(memberID: member.id)
        if Set(choices.map(\.holderName)).count > 1 {
            keyChoiceCar = summary
        } else {
            Task { await take(summary, key: choices.first) }
        }
    }

    func take(_ summary: CarSummary, key: KeyLocation?) async {
        keyChoiceCar = nil
        busyCarIDs.insert(summary.id)
        defer { busyCarIDs.remove(summary.id) }
        do {
            _ = try await services.trips.takeCar(carID: summary.id, keyID: key?.key.id, by: member)
            successCount += 1
        } catch {
            alert = AlertMessage(title: "Couldn't take \(summary.car.name)", error: error)
        }
    }

    func returnTapped(_ summary: CarSummary) {
        returningCar = summary
    }

    func returnCar(_ summary: CarSummary, keyLeftWith holder: KeyHolder) async {
        returningCar = nil
        busyCarIDs.insert(summary.id)
        defer { busyCarIDs.remove(summary.id) }
        do {
            try await services.trips.returnCar(carID: summary.id, by: member, keyLeftWith: holder)
            successCount += 1
        } catch {
            alert = AlertMessage(title: "Couldn't return \(summary.car.name)", error: error)
        }
    }

    func handOffTapped(_ key: KeyLocation) {
        handOffKey = key
    }

    func handOff(_ key: KeyLocation, to holder: KeyHolder) async {
        handOffKey = nil
        do {
            try await services.keys.handOff(keyID: key.id, to: holder, by: member)
            successCount += 1
        } catch {
            alert = AlertMessage(title: "Couldn't move the key", error: error)
        }
    }

    // MARK: Private

    private func apply(cars: [Car]) { self.cars = cars; rebuild() }
    private func apply(keys: [CarKey]) { self.keys = keys; rebuild() }
    private func apply(trips: [Trip]) { self.trips = trips; rebuild() }
    private func apply(members: [Member]) { self.members = members; rebuild() }

    private func fail(_ error: Error) {
        isLoading = false
        loadError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }

    private func rebuild() {
        guard let cars else { return }
        summaries = CarSummaryBuilder.build(
            cars: cars, keys: keys, activeTrips: trips, members: members, currentMemberID: member.id
        )
        isLoading = false
    }
}
