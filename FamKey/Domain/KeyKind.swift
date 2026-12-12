import Foundation

/// Whether a key is the car's main key or a spare (duplicate). The saved label comes from this.
enum KeyKind: String, CaseIterable, Identifiable, Sendable {
    case main
    case spare

    var id: String { rawValue }
    var title: String { self == .main ? "Main key" : "Spare key" }

    /// Reads a saved label back: "Main key" is main, anything else is a spare.
    init(label: String) {
        self = label.localizedCaseInsensitiveContains("main") ? .main : .spare
    }

    /// Labels for a car's keys in order. Repeats get a number: Main key, Spare key, Spare key 2.
    static func labels(for kinds: [KeyKind]) -> [String] {
        var counts: [KeyKind: Int] = [:]
        return kinds.map { kind in
            counts[kind, default: 0] += 1
            let count = counts[kind] ?? 1
            return count == 1 ? kind.title : "\(kind.title) \(count)"
        }
    }
}
