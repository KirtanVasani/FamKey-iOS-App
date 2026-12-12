import SwiftUI

/// One booking: time range on the left, car and who booked it on the right.
struct BookingRowView: View {
    let item: BookingItem

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .trailing, spacing: 0) {
                Text(item.reservation.startAt.formatted(date: .omitted, time: .shortened))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.text)
                Text(item.reservation.endAt.formatted(date: .omitted, time: .shortened))
                    .font(.footnote)
                    .foregroundStyle(Palette.textMuted)
            }
            .frame(width: 64, alignment: .trailing)
            .padding(.top, 14)

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(item.carName)
                        .font(.headline)
                        .foregroundStyle(Palette.text)
                    Spacer(minLength: 8)
                    if item.isNow {
                        Text("Now")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Palette.blue)
                    } else if item.isMine {
                        Text("You")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Palette.onAccent)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Palette.accent, in: RoundedRectangle(cornerRadius: 8))
                    }
                }
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(item.isMine ? Palette.accentText : (item.isNow ? Color(hex: 0xA9C9F5) : Palette.textMuted))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(fill: fill, stroke: stroke)
        }
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        let note = item.reservation.note.trimmingCharacters(in: .whitespaces)
        return note.isEmpty ? item.memberName : "\(item.memberName) · \(note)"
    }

    private var fill: Color {
        if item.isMine { return Palette.accentSoft }
        if item.isNow { return Color(hex: 0x101A24) }
        return Palette.surface
    }

    private var stroke: Color {
        if item.isMine { return Color(hex: 0x1E4630) }
        if item.isNow { return Color(hex: 0x1E3247) }
        return Palette.line
    }
}
