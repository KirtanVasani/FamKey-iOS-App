import SwiftUI

/// Small colored pill with a dot: Free, In use, Reserved or Service.
struct StatusBadge: View {
    let status: CarStatus

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(status.tint)
                .frame(width: 7, height: 7)
            Text(status.title)
                .font(.caption.weight(.bold))
                .foregroundStyle(status.tint)
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 24)
        .background(status.softTint, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Status: \(status.title)")
    }
}

#Preview {
    VStack(alignment: .leading) {
        ForEach(CarStatus.allCases, id: \.self) { status in
            StatusBadge(status: status)
        }
    }
    .padding()
    .screenBackground()
}
