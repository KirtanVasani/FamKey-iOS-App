import Foundation
import Network

/// Watches the phone's network using Apple's Network framework (no extra dependency).
struct NetworkConnectionMonitor: ConnectionMonitor {
    func updates() -> AsyncStream<Bool> {
        AsyncStream { continuation in
            let monitor = NWPathMonitor()
            monitor.pathUpdateHandler = { path in
                continuation.yield(path.status == .satisfied)
            }
            monitor.start(queue: DispatchQueue(label: "FamKey.NetworkConnectionMonitor"))
            continuation.onTermination = { _ in monitor.cancel() }
        }
    }
}

/// For the on-device backend and previews: there is no server, so the data is never out of date.
struct AlwaysOnlineMonitor: ConnectionMonitor {
    func updates() -> AsyncStream<Bool> {
        AsyncStream { continuation in
            continuation.yield(true)
            continuation.finish()
        }
    }
}
