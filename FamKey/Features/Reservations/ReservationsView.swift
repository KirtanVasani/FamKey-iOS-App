import SwiftUI

/// Upcoming reservations for all cars, with a week strip to jump to a day.
struct ReservationsView: View {
    @Bindable var viewModel: ReservationsViewModel
    var startsObserving = true

    @State private var pendingCancel: BookingItem?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ScreenHeader(title: "Reservations", subtitle: Date().formatted(.dateTime.month(.wide))) {
                        Button {
                            viewModel.newBookingTapped()
                        } label: {
                            Image(systemName: "plus")
                        }
                        .buttonStyle(.circleProminent)
                        .disabled(viewModel.cars.isEmpty)
                        .accessibilityLabel("New reservation")
                    }

                    WeekStripView(viewModel: viewModel)

                    content
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .screenBackground()
            .toolbar(.hidden, for: .navigationBar)
        }
        .task {
            guard startsObserving else { return }
            await viewModel.observe()
        }
        .sheet(item: $viewModel.reserveForm) { form in
            ReserveView(viewModel: form)
        }
        .confirmationDialog(
            "Cancel this reservation?",
            isPresented: Binding(get: { pendingCancel != nil }, set: { if !$0 { pendingCancel = nil } }),
            titleVisibility: .visible,
            presenting: pendingCancel
        ) { item in
            Button("Cancel Reservation", role: .destructive) {
                Task { await viewModel.cancel(item) }
            }
            Button("Keep It", role: .cancel) {}
        } message: { item in
            Text("\(item.carName), \(item.reservation.startAt.formatted(date: .abbreviated, time: .shortened))")
        }
        .alert(
            viewModel.alert?.title ?? "",
            isPresented: Binding(get: { viewModel.alert != nil }, set: { if !$0 { viewModel.alert = nil } }),
            presenting: viewModel.alert
        ) { _ in
            Button("OK", role: .cancel) {}
        } message: { alert in
            Text(alert.message)
        }
    }

    @ViewBuilder
    private var content: some View {
        if let error = viewModel.loadError {
            NoticeBanner(tone: .warning, systemImage: "wifi.exclamationmark", text: error)
        } else if viewModel.isLoading {
            ProgressView()
                .tint(Palette.accent)
                .frame(maxWidth: .infinity, minHeight: 200)
        } else if viewModel.agenda.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "calendar")
                    .font(.largeTitle)
                    .foregroundStyle(Palette.textFaint)
                    .accessibilityHidden(true)
                Text(viewModel.selectedDay == nil ? "No reservations coming up" : "Nothing reserved that day")
                    .font(.headline)
                    .foregroundStyle(Palette.text)
                Text("Reserve a vehicle so the family knows you need it.")
                    .font(.subheadline)
                    .foregroundStyle(Palette.textMuted)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 40)
        } else {
            ForEach(viewModel.agenda) { day in
                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel(dayTitle(day.day))
                    ForEach(day.items) { item in
                        BookingRowView(item: item)
                            .contextMenu {
                                if viewModel.canCancel(item) {
                                    Button("Cancel Reservation", systemImage: "xmark.circle", role: .destructive) {
                                        pendingCancel = item
                                    }
                                }
                            }
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    private func dayTitle(_ day: Date) -> String {
        if Calendar.current.isDateInToday(day) { return "Today" }
        if Calendar.current.isDateInTomorrow(day) { return "Tomorrow" }
        return day.formatted(.dateTime.weekday(.wide).day().month())
    }
}

#if DEBUG
#Preview {
    ReservationsView(viewModel: ReservationsViewModel(member: DemoData.dad, householdID: DemoData.householdID, services: PreviewSupport.services()))
}
#endif
