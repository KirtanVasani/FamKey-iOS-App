import SwiftUI

/// The main screen: every car, its status, where its key is, and one-tap Take / Return.
struct HomeView: View {
    @Bindable var viewModel: HomeViewModel
    var startsObserving = true
    var onProfile: () -> Void = {}
    var onManageCars: () -> Void = {}

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            content
                .screenBackground()
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: String.self) { carID in
                    CarDetailView(carID: carID, viewModel: viewModel)
                }
        }
        .task {
            guard startsObserving else { return }
            await viewModel.observe()
        }
        .sensoryFeedback(.success, trigger: viewModel.successCount)
        .sheet(item: $viewModel.returningCar) { summary in
            ReturnCarSheet(
                carName: summary.car.name,
                places: viewModel.keyPlaces,
                people: viewModel.otherMembers
            ) { holder in
                Task { await viewModel.returnCar(summary, keyLeftWith: holder) }
            } onKeepKey: {
                Task { await viewModel.returnCar(summary, keyLeftWith: .member(id: viewModel.member.id)) }
            }
        }
        .sheet(item: $viewModel.handOffKey) { key in
            HandOffSheet(
                key: key,
                carName: viewModel.summary(for: key.key.carId)?.car.name ?? "",
                recipients: viewModel.handOffRecipients(for: key),
                places: viewModel.handOffPlaces(for: key),
                currentMemberID: viewModel.member.id,
                endsTrip: viewModel.handOffEndsTrip(key)
            ) { holder in
                Task { await viewModel.handOff(key, to: holder) }
            }
        }
        .confirmationDialog(
            "Which key are you taking?",
            isPresented: Binding(
                get: { viewModel.keyChoiceCar != nil },
                set: { if !$0 { viewModel.keyChoiceCar = nil } }
            ),
            titleVisibility: .visible,
            presenting: viewModel.keyChoiceCar
        ) { summary in
            ForEach(summary.keysYouCanTake(memberID: viewModel.member.id)) { key in
                Button("\(key.key.label) · \(key.holderName)") {
                    Task { await viewModel.take(summary, key: key) }
                }
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert(
            viewModel.alert?.title ?? "",
            isPresented: Binding(
                get: { viewModel.alert != nil },
                set: { if !$0 { viewModel.alert = nil } }
            ),
            presenting: viewModel.alert
        ) { _ in
            Button("OK", role: .cancel) {}
        } message: { alert in
            Text(alert.message)
        }
    }

    @ViewBuilder
    private var content: some View {
        if let error = viewModel.loadError, viewModel.summaries.isEmpty {
            ContentUnavailableView {
                Label("Can't load cars", systemImage: "wifi.exclamationmark")
            } description: {
                Text(error)
            } actions: {
                Button("Try Again") { Task { await viewModel.observe() } }
                    .buttonStyle(.pill)
            }
            .foregroundStyle(Palette.text)
        } else if viewModel.isLoading {
            ProgressView("Loading cars…")
                .tint(Palette.accent)
                .foregroundStyle(Palette.textMuted)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    if viewModel.summaries.isEmpty {
                        EmptyGarageView(isAdmin: viewModel.member.isAdmin, onAddCar: onManageCars)
                    } else {
                        GarageStatsView { viewModel.count(of: $0) }
                        carsHeader
                        carGrid
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var header: some View {
        ScreenHeader(title: "Garage", subtitle: subtitle) {
            Button(action: onProfile) {
                InitialsAvatar(name: viewModel.member.displayName, size: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profile and settings")
        }
    }

    private var subtitle: String {
        let day = Date().formatted(.dateTime.weekday(.wide))
        let total = viewModel.summaries.count
        guard total > 0 else { return day }
        return "\(day) · \(viewModel.count(of: .available)) of \(total) free"
    }

    private var carsHeader: some View {
        HStack {
            Text("All cars")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.text)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            HStack(spacing: 6) {
                Circle().fill(Palette.accent).frame(width: 6, height: 6)
                Text("Live")
            }
            .font(.caption)
            .foregroundStyle(Palette.textMuted)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Updates live")
        }
        .padding(.top, 4)
    }

    private var carGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: typeSize.isAccessibilitySize ? 1 : 2)
        return LazyVGrid(columns: columns, spacing: 10) {
            ForEach(viewModel.summaries) { summary in
                NavigationLink(value: summary.id) {
                    CarTileView(
                        summary: summary,
                        action: viewModel.action(for: summary),
                        isBusy: viewModel.busyCarIDs.contains(summary.id),
                        onTake: { viewModel.takeTapped(summary) },
                        onReturn: { viewModel.returnTapped(summary) }
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

#if DEBUG
#Preview("Cars") {
    HomeView(viewModel: PreviewSupport.homeViewModel())
}

#Preview("Empty") {
    HomeView(viewModel: PreviewSupport.homeViewModel(state: PreviewSupport.emptyState))
}

#Preview("Loading") {
    HomeView(viewModel: PreviewSupport.homeViewModel(), startsObserving: false)
}

#Preview("Error") {
    HomeView(viewModel: PreviewSupport.failingHomeViewModel())
}
#endif
