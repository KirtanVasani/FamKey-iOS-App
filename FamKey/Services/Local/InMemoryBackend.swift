import Foundation

/// A backend that lives on this iPhone only. It stands in for Firebase/CloudKit until that choice is made.
///
/// It is an `actor`, so only one change runs at a time. That gives the same guarantee a Firestore
/// transaction gives: two "Take car" taps can never both succeed.
actor InMemoryBackend {
    private var state: BackendState
    private let fileURL: URL?
    private let now: @Sendable () -> Date
    private var listeners: [UUID: @Sendable (BackendState) -> Void] = [:]

    init(state: BackendState = BackendState(), fileURL: URL? = nil, now: @escaping @Sendable () -> Date = { Date() }) {
        self.state = state
        self.fileURL = fileURL
        self.now = now
    }

    /// Loads saved data from Application Support, or starts with the demo family.
    static func persistent() -> InMemoryBackend {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        let url = directory?.appendingPathComponent("FamKey", isDirectory: true).appendingPathComponent("local-store.json")
        var state = DemoData.state()
        if let url, let data = try? Data(contentsOf: url),
           let saved = try? JSONDecoder.famKey.decode(BackendState.self, from: data) {
            state = saved
        }
        return InMemoryBackend(state: state, fileURL: url)
    }

    // MARK: Observing

    /// Sends the current value immediately, then after every change.
    nonisolated func observe<T: Sendable>(_ transform: @escaping @Sendable (BackendState) -> T) -> AsyncThrowingStream<T, Error> {
        AsyncThrowingStream { continuation in
            let id = UUID()
            continuation.onTermination = { _ in
                Task { await self.removeListener(id) }
            }
            Task {
                await self.addListener(id) { state in
                    continuation.yield(transform(state))
                }
            }
        }
    }

    private func addListener(_ id: UUID, _ listener: @escaping @Sendable (BackendState) -> Void) {
        listeners[id] = listener
        listener(state)
    }

    private func removeListener(_ id: UUID) {
        listeners[id] = nil
    }

    // MARK: Writing

    /// Applies a change all-or-nothing: if `body` throws, nothing is saved.
    func mutate<T>(_ body: (inout BackendState, Date) throws -> T) rethrows -> T {
        var copy = state
        let result = try body(&copy, now())
        state = copy
        for listener in listeners.values { listener(state) }
        save()
        return result
    }

    func snapshot() -> BackendState { state }

    private func save() {
        guard let fileURL else { return }
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try JSONEncoder.famKey.encode(state)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            assertionFailure("Could not save local data: \(error)")
        }
    }
}

extension JSONEncoder {
    static var famKey: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

extension JSONDecoder {
    static var famKey: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
