import SwiftUI

extension CarStatus {
    var title: String {
        switch self {
        case .available: return "Free"
        case .inUse: return "In use"
        case .reserved: return "Reserved"
        case .inService: return "Service"
        }
    }

    var symbolName: String {
        switch self {
        case .available: return "checkmark.circle.fill"
        case .inUse: return "steeringwheel"
        case .reserved: return "calendar.badge.clock"
        case .inService: return "wrench.and.screwdriver.fill"
        }
    }

    /// Text and icon color for this status.
    var tint: Color {
        switch self {
        case .available: return Palette.accent
        case .inUse: return Palette.amber
        case .reserved: return Palette.blue
        case .inService: return Palette.grey
        }
    }

    /// Dark background behind `tint`, for pills and avatars.
    var softTint: Color {
        switch self {
        case .available: return Palette.accentSoft
        case .inUse: return Palette.amberSoft
        case .reserved: return Palette.blueSoft
        case .inService: return Palette.greySoft
        }
    }
}
