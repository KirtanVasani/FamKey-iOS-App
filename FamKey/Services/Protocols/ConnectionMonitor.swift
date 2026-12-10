import Foundation

/// Tells the app whether the phone can reach the internet right now.
protocol ConnectionMonitor: Sendable {
    /// Emits `true` when online and `false` when offline, starting with the current state.
    func updates() -> AsyncStream<Bool>
}
