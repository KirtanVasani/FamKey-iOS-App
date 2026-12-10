import Foundation

/// Which backend the app is talking to.
enum BackendMode: Sendable {
    /// Firebase project from GoogleService-Info.plist. Shared between phones.
    case firebase
    /// Firebase Local Emulator on this Mac (development only).
    case emulator
    /// On-device only. Used when Firebase isn't configured yet.
    case local

    var isShared: Bool { self != .local }
}
