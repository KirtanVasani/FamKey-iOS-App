import Foundation

/// A key being edited in the car editor, before it is saved.
struct KeyDraft: Identifiable, Hashable {
    let id: String
    var kind: KeyKind
    /// New keys: the place it is kept at to start with. Empty until chosen.
    var place: String
    /// Existing keys: where the key is right now ("Hall hook", "With Mom"). It moves by taking,
    /// returning and handing off, not by editing the car.
    let currentLocation: String?
    let isNew: Bool
}
