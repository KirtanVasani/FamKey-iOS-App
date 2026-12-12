import SwiftUI

/// One car in the Garage grid: photo, name, who has it, where the key is, and Take or Return.
struct CarTileView: View {
    let summary: CarSummary
    let action: CarAction
    let isBusy: Bool
    let onTake: () -> Void
    let onReturn: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                CarIcon(status: summary.status, kind: summary.car.kind, photoURL: summary.car.photoURL, size: 48)
                Spacer(minLength: 0)
                trailing
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(summary.car.name)
                    .font(.headline)
                    .foregroundStyle(Palette.text)
                    .lineLimit(2)
                Text(summary.statusLine)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(summary.status.tint)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Label(summary.mainKeyText, systemImage: "key.fill")
                    .font(.caption)
                    .foregroundStyle(Palette.textMuted)
                    .labelStyle(TightLabelStyle())
                    .lineLimit(1)
                    .accessibilityLabel("Key: \(summary.keyLocationText)")
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card()
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    @ViewBuilder
    private var trailing: some View {
        switch action {
        case .take:
            Button(action: onTake) { buttonLabel("Take") }
                .buttonStyle(.pill)
                .disabled(isBusy)
                .accessibilityLabel("Take \(summary.car.name)")
        case .giveBack:
            Button(action: onReturn) { buttonLabel("Return") }
                .buttonStyle(.pillQuiet)
                .disabled(isBusy)
                .accessibilityLabel("Return \(summary.car.name)")
        case .unavailable:
            if summary.status == .inUse, let name = summary.driver?.displayName {
                InitialsAvatar(name: name, size: 34, tint: Palette.amber, fill: Palette.amberSoft)
            } else {
                StatusBadge(status: summary.status)
            }
        }
    }

    private func buttonLabel(_ title: String) -> some View {
        ZStack {
            Text(title).opacity(isBusy ? 0 : 1)
            if isBusy { ProgressView().controlSize(.small) }
        }
    }
}

/// Icon and text closer together than the default label, for small metadata lines.
private struct TightLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon.font(.caption2)
            configuration.title
        }
    }
}

#if DEBUG
#Preview {
    let summaries = PreviewSupport.summaries(for: DemoData.dad)
    return LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
        ForEach(summaries) { summary in
            CarTileView(summary: summary, action: summary.action(for: DemoData.dad.id), isBusy: false, onTake: {}, onReturn: {})
        }
    }
    .padding()
    .screenBackground()
}
#endif
