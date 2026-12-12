import SwiftUI

/// The four tabs: Vehicles, Keys, Reservations and Family. Your profile opens from the avatar on each tab.
struct MainTabView: View {
    @State private var homeViewModel: HomeViewModel
    @State private var householdViewModel: HouseholdViewModel
    @State private var reservationsViewModel: ReservationsViewModel
    @State private var connectionViewModel: ConnectionViewModel
    @State private var isShowingProfile = false
    @State private var isManagingCars = false
    private let services: AppServices

    init(services: AppServices, session: SessionStore, member: Member, household: Household) {
        self.services = services
        _homeViewModel = State(initialValue: HomeViewModel(member: member, householdID: household.id, services: services))
        _householdViewModel = State(initialValue: HouseholdViewModel(household: household, member: member, services: services, session: session))
        _reservationsViewModel = State(initialValue: ReservationsViewModel(member: member, householdID: household.id, services: services))
        _connectionViewModel = State(initialValue: ConnectionViewModel(monitor: services.connection))
    }

    var body: some View {
        TabView {
            HomeView(
                viewModel: homeViewModel,
                onProfile: { isShowingProfile = true },
                onManageCars: { isManagingCars = true }
            )
            .tabItem { Label("Vehicles", systemImage: "car.side.fill") }

            KeysView(viewModel: homeViewModel, onProfile: { isShowingProfile = true })
                .tabItem { Label("Keys", systemImage: "key.fill") }

            ReservationsView(viewModel: reservationsViewModel)
                .tabItem { Label("Reservations", systemImage: "calendar") }

            FamilyView(
                viewModel: householdViewModel,
                carDriven: { homeViewModel.carDriven(by: $0) },
                onProfile: { isShowingProfile = true }
            )
            .tabItem { Label("Family", systemImage: "person.2.fill") }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if let text = connectionViewModel.bannerText {
                OfflineBanner(text: text)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.25), value: connectionViewModel.isOffline)
        .task { await connectionViewModel.observe() }
        .toolbarBackground(Palette.tabBar, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .sheet(isPresented: $isShowingProfile) {
            ProfileView(viewModel: householdViewModel, services: services)
        }
        .sheet(isPresented: $isManagingCars) {
            NavigationStack {
                ManageCarsView(viewModel: ManageCarsViewModel(
                    householdID: householdViewModel.household.id,
                    member: householdViewModel.member,
                    services: services
                ))
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done") { isManagingCars = false }
                    }
                }
            }
            .tint(Palette.accent)
        }
    }
}

#if DEBUG
#Preview {
    MainTabView(
        services: PreviewSupport.services(),
        session: SessionStore(defaults: UserDefaults(suiteName: "preview") ?? .standard),
        member: DemoData.dad,
        household: DemoData.household
    )
    .preferredColorScheme(.dark)
}
#endif
