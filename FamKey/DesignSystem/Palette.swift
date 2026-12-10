import SwiftUI

/// FamKey's colors, from the approved design: deep green-black surfaces with one mint accent.
/// The app is dark only, so these are fixed values rather than light/dark pairs.
enum Palette {
    // Surfaces, back to front.
    static let background = Color(hex: 0x0A0F0D)
    static let surface = Color(hex: 0x121A16)
    static let surfaceRaised = Color(hex: 0x1B2620)
    static let sheet = Color(hex: 0x141D18)
    static let tabBar = Color(hex: 0x0E1512)
    static let line = Color(hex: 0x1D2823)
    static let lineStrong = Color(hex: 0x2A3A32)

    // Text. Every pair passes 4.5:1 on `surface` and `background`.
    static let text = Color(hex: 0xEEF3F0)
    static let textMuted = Color(hex: 0x93A39A)
    static let textFaint = Color(hex: 0x7D8D84)

    // Accent: primary actions and "free".
    static let accent = Color(hex: 0x4ADE80)
    static let onAccent = Color(hex: 0x06200F)
    static let accentSoft = Color(hex: 0x123322)
    static let accentText = Color(hex: 0x8EF0B4)

    // Status.
    static let amber = Color(hex: 0xF5B544)
    static let amberSoft = Color(hex: 0x3A2E14)
    static let blue = Color(hex: 0x7CB2FF)
    static let blueSoft = Color(hex: 0x1A2A3A)
    static let grey = Color(hex: 0xB4BEB9)
    static let greySoft = Color(hex: 0x232A27)

    /// Problems such as a booking overlap. Orange, not red, so it never reads as the opposite of the green accent.
    static let warning = Color(hex: 0xFF8A4C)
    static let warningSoft = Color(hex: 0x2A1810)
    static let destructive = Color(hex: 0xFF8A7A)
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}
