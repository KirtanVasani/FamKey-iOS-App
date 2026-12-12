import SwiftUI

/// Seven day buttons. A dot marks days with bookings; tapping a day filters the list.
struct WeekStripView: View {
    @Bindable var viewModel: ReservationsViewModel

    var body: some View {
        HStack(spacing: 4) {
            ForEach(viewModel.days, id: \.self) { day in
                let selected = viewModel.isSelected(day)
                let today = viewModel.isToday(day)
                Button {
                    viewModel.select(day)
                } label: {
                    VStack(spacing: 2) {
                        Text(day.formatted(.dateTime.weekday(.abbreviated)))
                            .font(.caption.weight(selected ? .semibold : .regular))
                            .foregroundStyle(selected ? Palette.onAccent : Palette.textMuted)
                        Text(day.formatted(.dateTime.day()))
                            .font(.headline)
                            .foregroundStyle(selected ? Palette.onAccent : Palette.text)
                        Circle()
                            .fill(viewModel.hasBookings(on: day) ? (selected ? Palette.onAccent : Palette.blue) : .clear)
                            .frame(width: 4, height: 4)
                    }
                    .frame(maxWidth: .infinity, minHeight: 62)
                    .background(selected ? Palette.accent : Palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay {
                        if today && !selected {
                            RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Palette.accent.opacity(0.6))
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
                .accessibilityValue(viewModel.hasBookings(on: day) ? "Has reservations" : "")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}
