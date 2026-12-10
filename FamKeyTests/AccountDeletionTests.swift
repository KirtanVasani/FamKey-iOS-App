import Foundation
import Testing
@testable import FamKey

/// Deleting an account on the on-device backend, and the Profile view model around it.
/// The Firebase version is covered in `FirestoreBackendTests` against the emulator.
@MainActor
struct AccountDeletionTests {
    @Test func someoneDrivingMustReturnTheCarFirst() async {
        let backend = TestData.backend()
        // In the demo family Mom is driving the Fortuner.
        await #expect(throws: FamKeyError.returnCarBeforeDeleting) {
            try await backend.deleteAccountData(member: DemoData.mom)
        }
        #expect(await backend.snapshot().members.contains { $0.id == DemoData.mom.id })
    }

    @Test func someoneHoldingAKeyMustHandItOffFirst() async {
        let backend = TestData.backend()
        // Uncle holds the Creta's main key but isn't driving.
        await #expect(throws: FamKeyError.handOffKeysBeforeDeleting) {
            try await backend.deleteAccountData(member: DemoData.uncle)
        }
    }

    @Test func deletingRemovesMemberAndTheirBookings() async throws {
        let backend = TestData.backend()
        let booking = Reservation(
            id: "r-dad", carId: "car-city", memberId: DemoData.dad.id,
            startAt: TestData.start.addingTimeInterval(3600), endAt: TestData.start.addingTimeInterval(7200), note: ""
        )
        try await backend.reserve(booking, in: DemoData.householdID)

        try await backend.deleteAccountData(member: DemoData.dad)

        let state = await backend.snapshot()
        #expect(!state.members.contains { $0.id == DemoData.dad.id })
        #expect(!state.reservations.contains { $0.memberId == DemoData.dad.id })
        #expect(!state.cars.isEmpty, "Other people are still in the family, so its cars stay")
    }

    @Test func lastPersonOutDeletesTheFamily() async throws {
        let backend = InMemoryBackend(fileURL: nil)
        let (household, admin) = try await backend.createHousehold(name: "Solo", adminName: "Me")
        let car = Car(id: "c1", householdId: household.id, name: "Swift", plate: "", photoURL: nil, status: .available)
        try await backend.addCar(car, keys: [CarKey(id: "k1", carId: "c1", label: "Main key", holder: .place("Hook"))])

        try await backend.deleteAccountData(member: admin)

        let state = await backend.snapshot()
        #expect(state.households.isEmpty)
        #expect(state.cars.isEmpty)
        #expect(state.keys.isEmpty)
    }

    @Test func profileSignsOutAfterDeleting() async {
        let accounts = FakeAccountService()
        var services = AppServices.local(TestData.backend())
        services.accounts = accounts
        services.mode = .firebase
        let session = SessionStore(defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)") ?? .standard)
        session.signIn(household: DemoData.household, member: DemoData.dad)
        let viewModel = HouseholdViewModel(household: DemoData.household, member: DemoData.dad, services: services, session: session)

        await viewModel.deleteAccount(apple: nil)

        #expect(await accounts.deletedMemberIDs == [DemoData.dad.id])
        #expect(session.member == nil)
        #expect(viewModel.alert == nil)
    }

    @Test func profileShowsWhyDeletingFailed() async {
        let services = AppServices.local(TestData.backend())
        let session = SessionStore(defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)") ?? .standard)
        let viewModel = HouseholdViewModel(household: DemoData.household, member: DemoData.mom, services: services, session: session)

        await viewModel.deleteAccount(apple: nil)

        #expect(viewModel.alert?.message == FamKeyError.returnCarBeforeDeleting.errorDescription)
    }
}
