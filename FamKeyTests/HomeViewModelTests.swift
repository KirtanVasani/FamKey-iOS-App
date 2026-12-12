import Foundation
import Testing
@testable import FamKey

@MainActor
struct HomeViewModelTests {
    private func makeViewModel(member: Member, backend: InMemoryBackend = TestData.backend()) -> (HomeViewModel, Task<Void, Never>) {
        let viewModel = HomeViewModel(member: member, householdID: DemoData.householdID, services: .local(backend))
        let task = Task { await viewModel.observe() }
        return (viewModel, task)
    }

    @Test func loadsSummariesFromStreams() async {
        let (viewModel, task) = makeViewModel(member: DemoData.dad)
        defer { task.cancel() }
        #expect(await waitUntil { viewModel.summaries.count == 5 })
        #expect(!viewModel.isLoading)
    }

    @Test func takingACarInUseShowsWhoHasIt() async throws {
        let (viewModel, task) = makeViewModel(member: DemoData.dad)
        defer { task.cancel() }
        #expect(await waitUntil { !viewModel.summaries.isEmpty })
        let fortuner = try #require(viewModel.summary(for: "car-fortuner"))

        await viewModel.take(fortuner, key: nil)

        #expect(viewModel.alert?.message == "Mom just took this vehicle.")
    }

    @Test func keysInDifferentPlacesAskWhichKey() async throws {
        let (viewModel, task) = makeViewModel(member: DemoData.aunt)
        defer { task.cancel() }
        #expect(await waitUntil { !viewModel.summaries.isEmpty })
        let city = try #require(viewModel.summary(for: "car-city"))

        viewModel.takeTapped(city)

        #expect(viewModel.keyChoiceCar?.id == "car-city")
    }

    @Test func keysInOnePlaceTakeInOneTap() async throws {
        let (viewModel, task) = makeViewModel(member: DemoData.aunt)
        defer { task.cancel() }
        #expect(await waitUntil { !viewModel.summaries.isEmpty })
        let seltos = try #require(viewModel.summary(for: "car-seltos"))

        viewModel.takeTapped(seltos)

        #expect(viewModel.keyChoiceCar == nil)
        // Trips and keys arrive on separate streams, so wait until both show the change.
        #expect(await waitUntil {
            guard let seltos = viewModel.summary(for: "car-seltos") else { return false }
            return seltos.isDriven(by: DemoData.aunt.id) && seltos.keys.contains { $0.holderName == "With you" }
        })
    }

    @Test func returnCarUpdatesListLive() async throws {
        let (viewModel, task) = makeViewModel(member: DemoData.mom)
        defer { task.cancel() }
        #expect(await waitUntil { !viewModel.summaries.isEmpty })
        let fortuner = try #require(viewModel.summary(for: "car-fortuner"))
        #expect(viewModel.action(for: fortuner) == .giveBack)

        await viewModel.returnCar(fortuner, keyLeftWith: .place("Hall key hook"))

        #expect(await waitUntil { viewModel.summary(for: "car-fortuner")?.status == .available })
        #expect(viewModel.successCount == 1)
    }

    @Test func handOffRecipientsExcludeCurrentHolder() async throws {
        let (viewModel, task) = makeViewModel(member: DemoData.mom)
        defer { task.cancel() }
        #expect(await waitUntil { viewModel.members.count == 5 && !viewModel.summaries.isEmpty })
        let key = try #require(viewModel.summary(for: "car-fortuner")?.keys.first { $0.id == "key-fortuner-1" })

        #expect(!viewModel.handOffRecipients(for: key).contains { $0.id == DemoData.mom.id })
        #expect(viewModel.handOffEndsTrip(key))
    }
}
