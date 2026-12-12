import Foundation
import Observation

/// Tracks whether the phone is offline, so screens can say the data may be out of date.
@Observable
@MainActor
final class ConnectionViewModel {
    private(set) var isOffline = false
    /// When the phone went offline. What's on screen is what it last saw around this time.
    private(set) var offlineSince: Date?

    private let monitor: any ConnectionMonitor
    private let now: @Sendable () -> Date

    init(monitor: any ConnectionMonitor, now: @escaping @Sendable () -> Date = { Date() }) {
        self.monitor = monitor
        self.now = now
    }

    var bannerText: String? {
        guard isOffline else { return nil }
        let time = offlineSince.map { " since \($0.formatted(date: .omitted, time: .shortened))" } ?? ""
        return "Offline\(time). You're seeing the last update this phone got. Taking, returning and reserving need a connection."
    }

    /// Runs until the calling task is cancelled.
    func observe() async {
        for await isOnline in monitor.updates() {
            update(isOnline: isOnline)
        }
    }

    func update(isOnline: Bool) {
        if isOnline {
            isOffline = false
            offlineSince = nil
        } else if !isOffline {
            isOffline = true
            offlineSince = now()
        }
    }
}
