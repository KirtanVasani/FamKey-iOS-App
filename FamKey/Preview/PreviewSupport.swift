#if DEBUG
import Foundation

/// Ready-made data and ViewModels for SwiftUI previews.
@MainActor
enum PreviewSupport {
    static var emptyState: BackendState {
        BackendState(households: [DemoData.household], members: [DemoData.dad])
    }

    static func services(_ state: BackendState = DemoData.state()) -> AppServices {
        .local(InMemoryBackend(state: state))
    }

    static func summaries(for member: Member) -> [CarSummary] {
        let state = DemoData.state()
        return CarSummaryBuilder.build(
            cars: state.cars, keys: state.keys, activeTrips: state.trips,
            members: state.members, currentMemberID: member.id
        )
    }

    static func homeViewModel(state: BackendState = DemoData.state(), member: Member = DemoData.dad) -> HomeViewModel {
        HomeViewModel(member: member, householdID: DemoData.householdID, services: services(state))
    }

    /// A view model that starts listening immediately, for screens that don't call `observe()` themselves.
    static func loadedHomeViewModel() -> HomeViewModel {
        let viewModel = homeViewModel()
        Task { await viewModel.observe() }
        return viewModel
    }

    static func failingHomeViewModel() -> HomeViewModel {
        let failing = FailingRepositories()
        let services = AppServices(households: failing, cars: failing, keys: failing, trips: failing, reservations: failing)
        return HomeViewModel(member: DemoData.dad, householdID: DemoData.householdID, services: services)
    }

    static func householdViewModel(member: Member) -> HouseholdViewModel {
        HouseholdViewModel(
            household: DemoData.household,
            member: member,
            services: services(),
            session: SessionStore(defaults: UserDefaults(suiteName: "preview") ?? .standard)
        )
    }
}
#endif
