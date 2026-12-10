import Foundation

/// A key being edited in the car editor, before it is saved.
struct KeyDraft: Identifiable, Hashable {
    let id: String
    var label: String
    /// Only used for new keys: the hook it starts on.
    var startingPlace: String
    let isNew: Bool
}
