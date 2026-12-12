import Foundation

/// Rules for the places a family keeps keys. Each family types its own; there are no built-in places.
enum KeyPlaces {
    static let maxLength = 40

    /// Trims spaces. Nil when empty, too long, or already in the list (ignoring capital letters).
    static func cleaned(_ name: String, existing: [String]) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= maxLength else { return nil }
        guard !existing.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) else { return nil }
        return trimmed
    }

    /// Why a name can't be added, for showing under the text field. Nil when it can.
    static func problem(with name: String, existing: [String]) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        if trimmed.count > maxLength { return "Keep it under \(maxLength) letters." }
        if existing.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) { return "That place is already on the list." }
        return nil
    }

    /// The family's places, plus any place a key is sitting at that was later removed from the list,
    /// so no key ever points at a place the app doesn't show.
    static func all(saved: [String], keys: [CarKey]) -> [String] {
        let extra = Set(keys.compactMap(\.holder.placeName)).filter { !saved.contains($0) }.sorted()
        return saved + extra
    }
}
