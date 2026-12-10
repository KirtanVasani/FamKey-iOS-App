import SwiftUI

/// Four counts across the top of the Garage: Free, In use, Reserved, Service.
struct GarageStatsView: View {
    let count: (CarStatus) -> Int

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: typeSize.isAccessibilitySize ? 2 : 4)
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(CarStatus.allCases, id: \.self) { status in
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(count(status))")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(status.tint)
                        .contentTransition(.numericText())
                    Text(status.title)
                        .font(.caption)
                        .foregroundStyle(Palette.textMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card(radius: 16)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(count(status)) \(status.title)")
            }
        }
    }
}
