import SwiftUI

/// One car: photo, status, who has it and since when, every key, and the main action at the bottom.
struct CarDetailView: View {
    let carID: String
    @Bindable var viewModel: HomeViewModel

    @State private var reserveViewModel: ReserveViewModel?

    var body: some View {
        Group {
            if let summary = viewModel.summary(for: carID) {
                content(summary)
            } else {
                ContentUnavailableView(
                    "Vehicle Removed",
                    systemImage: "car.side",
                    description: Text("This vehicle is no longer in your family's list.")
                )
                .foregroundStyle(Palette.text)
            }
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .sheet(item: $reserveViewModel) { model in
            ReserveView(viewModel: model)
        }
    }

    private func content(_ summary: CarSummary) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CarIcon(status: summary.status, kind: summary.car.kind, photoURL: summary.car.photoURL, size: 200, fillsWidth: true)

                titleBlock(summary)

                if let trip = summary.activeTrip {
                    NoticeBanner(
                        tone: summary.isDriven(by: viewModel.member.id) ? .success : .info,
                        systemImage: "clock.fill",
                        text: "\(summary.driverName ?? "Someone") took it at \(trip.startedAt.formatted(date: .omitted, time: .shortened))."
                    )
                }

                keysSection(summary)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) {
            actionBar(summary)
        }
    }

    private func titleBlock(_ summary: CarSummary) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(summary.car.name)
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(Palette.text)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                StatusBadge(status: summary.status)
            }
            if !summary.car.plate.isEmpty {
                Text(summary.car.plate)
                    .font(.subheadline.weight(.semibold))
                    .tracking(0.8)
                    .foregroundStyle(Palette.text.opacity(0.85))
                    .padding(.horizontal, 10)
                    .frame(minHeight: 26)
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Palette.lineStrong))
                    .accessibilityLabel("Number plate \(summary.car.plate)")
            }
        }
    }

    private func keysSection(_ summary: CarSummary) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("Keys")
            VStack(spacing: 0) {
                if summary.keys.isEmpty {
                    Text("No keys added for this vehicle.")
                        .font(.subheadline)
                        .foregroundStyle(Palette.textMuted)
                        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                }
                ForEach(Array(summary.keys.enumerated()), id: \.element.id) { index, key in
                    if index > 0 { RowDivider() }
                    keyRow(key)
                }
            }
            .padding(.horizontal, 14)
            .card()
            Text("Anyone can pick up a key from a hook. A key with a person can be moved by them or an admin.")
                .font(.footnote)
                .foregroundStyle(Palette.textMuted)
        }
    }

    private func keyRow(_ key: KeyLocation) -> some View {
        HStack(spacing: 12) {
            IconTile(
                systemImage: key.isAtPlace ? "key.fill" : "person.fill",
                tint: key.isAtPlace ? Palette.accent : Palette.amber
            )
            VStack(alignment: .leading, spacing: 2) {
                Text(key.key.label)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Palette.text)
                Text(key.holderName)
                    .font(.subheadline)
                    .foregroundStyle(Palette.textMuted)
            }
            Spacer(minLength: 8)
            if viewModel.canHandOff(key) {
                Button("Hand Off") { viewModel.handOffTapped(key) }
                    .buttonStyle(.pillQuiet)
                    .accessibilityLabel("Hand off \(key.key.label)")
            }
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .contain)
    }

    private func actionBar(_ summary: CarSummary) -> some View {
        HStack(spacing: 10) {
            Button {
                reserveViewModel = viewModel.reserveViewModel(carID: summary.id)
            } label: {
                Label("Reserve", systemImage: "calendar")
            }
            .buttonStyle(SecondaryButtonStyle(height: 56, fullWidth: false))

            primaryAction(summary)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(Palette.background.ignoresSafeArea())
        .overlay(alignment: .top) { RowDivider() }
    }

    @ViewBuilder
    private func primaryAction(_ summary: CarSummary) -> some View {
        let isBusy = viewModel.busyCarIDs.contains(summary.id)
        switch viewModel.action(for: summary) {
        case .take:
            Button("Take") { viewModel.takeTapped(summary) }
                .buttonStyle(.primary)
                .disabled(isBusy)
        case .giveBack:
            Button("Return") { viewModel.returnTapped(summary) }
                .buttonStyle(.primary)
                .disabled(isBusy)
        case .unavailable(let reason):
            Label(reason, systemImage: "lock.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.textMuted)
                .frame(maxWidth: .infinity, minHeight: 56)
                .card(radius: 18, fill: Palette.surfaceRaised, stroke: .clear)
        }
    }
}

#if DEBUG
#Preview("Free") {
    NavigationStack {
        CarDetailView(carID: "car-city", viewModel: PreviewSupport.loadedHomeViewModel())
    }
}

#Preview("In use by someone else") {
    NavigationStack {
        CarDetailView(carID: "car-fortuner", viewModel: PreviewSupport.loadedHomeViewModel())
    }
}

#Preview("Removed") {
    NavigationStack {
        CarDetailView(carID: "missing", viewModel: PreviewSupport.loadedHomeViewModel())
    }
}
#endif
