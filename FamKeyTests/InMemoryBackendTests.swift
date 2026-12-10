import Foundation
import Testing
@testable import FamKey

struct InMemoryBackendTests {
    @Test func onlyOneOfTwoSimultaneousTakesSucceeds() async throws {
        let backend = TestData.backend()
        async let first: Result<Trip, Error> = Result { try await backend.takeCar(carID: "car-city", keyID: nil, by: DemoData.dad) }
        async let second: Result<Trip, Error> = Result { try await backend.takeCar(carID: "car-city", keyID: nil, by: DemoData.aunt) }
        let results = await [first, second]

        let successes = results.filter { if case .success = $0 { return true } else { return false } }
        #expect(successes.count == 1)
        let failure = results.compactMap { result -> FamKeyError? in
            if case .failure(let error) = result { return error as? FamKeyError }
            return nil
        }.first
        #expect(failure == .carAlreadyInUse(by: "Dad") || failure == .carAlreadyInUse(by: "Aunt"))
        let active = await backend.snapshot().trips.filter { $0.carId == "car-city" && $0.isActive }
        #expect(active.count == 1)
    }

    @Test func takingMarksCarInUseAndKeyHeldByMe() async throws {
        let backend = TestData.backend()
        _ = try await backend.takeCar(carID: "car-city", keyID: "key-city-1", by: DemoData.aunt)
        let state = await backend.snapshot()
        #expect(state.cars.first { $0.id == "car-city" }?.status == .inUse)
        #expect(state.keys.first { $0.id == "key-city-1" }?.holder == .member(id: DemoData.aunt.id))
        #expect(state.keys.first { $0.id == "key-city-2" }?.holder == .place("10th floor hook"))
    }

    @Test func cannotTakeCarInService() async {
        let backend = TestData.backend()
        await #expect(throws: FamKeyError.carInService) {
            _ = try await backend.takeCar(carID: "car-creta", keyID: nil, by: DemoData.dad)
        }
    }

    @Test func returningMovesDriversKeysToChosenPlace() async throws {
        let backend = TestData.backend()
        try await backend.returnCar(carID: "car-fortuner", by: DemoData.mom, keyLeftWith: .place("7th floor hook"))
        let state = await backend.snapshot()
        #expect(state.activeTrip(forCar: "car-fortuner") == nil)
        #expect(state.cars.first { $0.id == "car-fortuner" }?.status == .available)
        #expect(state.keys.first { $0.id == "key-fortuner-1" }?.holder == .place("7th floor hook"))
        #expect(state.trips.first { $0.id == "trip-fortuner" }?.keyReturnedTo == "7th floor hook")
        // The spare that was already on a hook stays where it was.
        #expect(state.keys.first { $0.id == "key-fortuner-2" }?.holder == .place("10th floor hook"))
    }

    @Test func memberCannotReturnSomeoneElsesTrip() async {
        let backend = TestData.backend()
        await #expect(throws: FamKeyError.notYourTrip) {
            try await backend.returnCar(carID: "car-fortuner", by: DemoData.aunt, keyLeftWith: .place("7th floor hook"))
        }
    }

    @Test func handingOffKeyWhileDrivingEndsTrip() async throws {
        let backend = TestData.backend()
        try await backend.handOff(keyID: "key-fortuner-1", to: .member(id: DemoData.dad.id), by: DemoData.mom)
        let state = await backend.snapshot()
        #expect(state.keys.first { $0.id == "key-fortuner-1" }?.holder == .member(id: DemoData.dad.id))
        #expect(state.activeTrip(forCar: "car-fortuner") == nil)
        #expect(state.trips.first { $0.id == "trip-fortuner" }?.keyReturnedTo == "With Dad")
    }

    @Test func handingOffSomeoneElsesKeyFailsAndChangesNothing() async throws {
        let backend = TestData.backend()
        await #expect(throws: FamKeyError.keyNotHeldByYou) {
            try await backend.handOff(keyID: "key-fortuner-1", to: .member(id: DemoData.aunt.id), by: DemoData.aunt)
        }
        let state = await backend.snapshot()
        #expect(state.keys.first { $0.id == "key-fortuner-1" }?.holder == .member(id: DemoData.mom.id))
    }

    @Test func overlappingReservationIsRejected() async throws {
        let backend = TestData.backend()
        try await backend.reserve(TestData.reservation("a", car: "car-city", from: 9, to: 12), in: DemoData.householdID)
        await #expect(throws: FamKeyError.reservationOverlaps) {
            try await backend.reserve(TestData.reservation("b", car: "car-city", from: 11, to: 13), in: DemoData.householdID)
        }
        #expect(await backend.snapshot().reservations.count == 1)
    }

    @Test func joinWithInviteCodeIgnoresCaseAndSpaces() async throws {
        let backend = TestData.backend()
        let (household, member) = try await backend.joinHousehold(inviteCode: " demo 42 ", displayName: "Kirtan")
        #expect(household.id == DemoData.householdID)
        #expect(member.role == .member)
    }

    @Test func joinWithWrongCodeFails() async {
        let backend = TestData.backend()
        await #expect(throws: FamKeyError.householdNotFound) {
            _ = try await backend.joinHousehold(inviteCode: "NOPE99", displayName: "X")
        }
    }

    @Test func createdHouseholdMakesCreatorAdmin() async throws {
        let backend = InMemoryBackend()
        let (household, member) = try await backend.createHousehold(name: "Family", adminName: "Kirtan")
        #expect(member.role == .admin)
        #expect(household.inviteCode.count == InviteCode.length)
    }

    @Test func lastAdminLeavingPromotesSomeone() async throws {
        let backend = InMemoryBackend()
        let (household, admin) = try await backend.createHousehold(name: "Family", adminName: "A")
        _ = try await backend.joinHousehold(inviteCode: household.inviteCode, displayName: "B")
        try await backend.leaveHousehold(member: admin)
        let members = await backend.snapshot().members
        #expect(members.count == 1)
        #expect(members.first?.role == .admin)
    }

    @Test func cannotDeleteCarInUse() async {
        let backend = TestData.backend()
        await #expect(throws: FamKeyError.carInUseCannotDelete) {
            try await backend.deleteCar(id: "car-fortuner", in: DemoData.householdID)
        }
    }
}

private extension Result where Failure == Error {
    init(catching body: () async throws -> Success) async {
        do { self = .success(try await body()) } catch { self = .failure(error) }
    }
}
