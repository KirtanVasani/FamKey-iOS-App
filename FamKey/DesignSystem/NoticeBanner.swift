import SwiftUI

/// A tinted one-line message, such as an upcoming booking or an overlap warning.
struct NoticeBanner: View {
    enum Tone {
        case info, warning, success

        var tint: Color {
            switch self {
            case .info: Palette.blue
            case .warning: Palette.warning
            case .success: Palette.accent
            }
        }

        var fill: Color {
            switch self {
            case .info: Color(hex: 0x101A24)
            case .warning: Palette.warningSoft
            case .success: Palette.accentSoft
            }
        }

        var stroke: Color {
            switch self {
            case .info: Color(hex: 0x1E3247)
            case .warning: Color(hex: 0x5A3020)
            case .success: Color(hex: 0x1E4630)
            }
        }
    }

    let tone: Tone
    let systemImage: String
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: systemImage)
                .foregroundStyle(tone.tint)
                .accessibilityHidden(true)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .card(radius: 16, fill: tone.fill, stroke: tone.stroke)
        .accessibilityElement(children: .combine)
    }
}
