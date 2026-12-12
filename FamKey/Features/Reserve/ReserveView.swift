import SwiftUI

/// Reserve a car: pick the car, the day and the time. Overlaps are shown before you can save.
struct ReserveView: View {
    @Bindable var viewModel: ReserveViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    carPicker
                    dayPicker
                    timePickers
                    timeline
                    if let text = viewModel.conflictText {
                        NoticeBanner(tone: .warning, systemImage: "exclamationmark.triangle.fill", text: text)
                    } else if viewModel.isInPast {
                        NoticeBanner(tone: .warning, systemImage: "clock.badge.exclamationmark", text: "That time has already passed.")
                    }
                    notePicker
                }
                .padding(20)
            }
            .scrollIndicators(.hidden)
            .screenBackground()
            .navigationTitle("Reserve a vehicle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Palette.background, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .tint(Palette.textMuted)
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    Task { await viewModel.save() }
                } label: {
                    ZStack {
                        Text(viewModel.saveTitle).opacity(viewModel.isSaving ? 0 : 1)
                        if viewModel.isSaving { ProgressView().tint(Palette.onAccent) }
                    }
                }
                .buttonStyle(.primary)
                .disabled(!viewModel.canSave)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(Palette.background.ignoresSafeArea())
            }
            .task(id: viewModel.selectedCarID) {
                await viewModel.observeReservations()
            }
            .onChange(of: viewModel.didSave) { _, saved in
                if saved { dismiss() }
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
        .tint(Palette.accent)
        .sensoryFeedback(.success, trigger: viewModel.didSave)
    }

    private var carPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("Vehicle")
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(viewModel.cars) { car in
                        choiceChip(
                            car.name,
                            isSelected: car.id == viewModel.selectedCarID,
                            isDisabled: car.status == .inService
                        ) {
                            viewModel.selectedCarID = car.id
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private var dayPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("Day")
            Picker("Day", selection: $viewModel.dayChoice) {
                ForEach(ReserveViewModel.DayChoice.allCases) { choice in
                    Text(choice.title).tag(choice)
                }
            }
            .pickerStyle(.segmented)
            if viewModel.dayChoice == .other {
                DatePicker("Date", selection: $viewModel.day, in: Date()..., displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .padding(8)
                    .card()
            }
        }
    }

    private var timePickers: some View {
        HStack(spacing: 10) {
            timeTile("From", selection: $viewModel.startTime, isProblem: false)
            timeTile(
                viewModel.endsNextDay ? "Until (next day)" : "Until",
                selection: $viewModel.endTime,
                isProblem: viewModel.conflict != nil
            )
        }
    }

    private func timeTile(_ title: String, selection: Binding<Date>, isProblem: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.footnote)
                .foregroundStyle(Palette.textMuted)
            DatePicker(title, selection: selection, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .datePickerStyle(.compact)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(stroke: isProblem ? Palette.warning : Palette.lineStrong, strokeWidth: isProblem ? 2 : 1)
    }

    /// The chosen day from midnight to midnight: existing bookings in blue, yours on top.
    private var timeline: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 8).fill(Palette.surface)
                    ForEach(viewModel.bookedSegments) { segment in
                        Rectangle()
                            .fill(Palette.blueSoft)
                            .frame(width: max(2, proxy.size.width * (segment.end - segment.start)))
                            .offset(x: proxy.size.width * segment.start)
                    }
                    if let draft = viewModel.draftSegment {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(viewModel.conflict == nil ? Palette.accent.opacity(0.7) : Palette.warning.opacity(0.7))
                            .frame(width: max(2, proxy.size.width * (draft.end - draft.start)), height: 16)
                            .offset(x: proxy.size.width * draft.start)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .frame(height: 28)
            HStack {
                ForEach(["00", "06", "12", "18", "24"], id: \.self) { hour in
                    Text(hour)
                    if hour != "24" { Spacer() }
                }
            }
            .font(.caption2)
            .foregroundStyle(Palette.textMuted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(viewModel.bookedSegments.isEmpty ? "No other reservations on this day" : "\(viewModel.bookedSegments.count) other reservations on this day")
    }

    private var notePicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("What for (optional)")
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(ReserveViewModel.notePresets, id: \.self) { preset in
                        choiceChip(preset, isSelected: viewModel.note == preset) {
                            viewModel.toggleNote(preset)
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private func choiceChip(_ title: String, isSelected: Bool, isDisabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? Palette.background : (isDisabled ? Palette.textFaint : Palette.text))
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(isSelected ? Palette.text : Palette.surface, in: Capsule())
                .overlay { if !isSelected { Capsule().strokeBorder(Palette.lineStrong) } }
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#if DEBUG
#Preview {
    let state = DemoData.state()
    return ReserveView(viewModel: ReserveViewModel(
        cars: state.cars,
        members: state.members,
        member: DemoData.dad,
        householdID: DemoData.householdID,
        services: PreviewSupport.services(state)
    ))
}
#endif
