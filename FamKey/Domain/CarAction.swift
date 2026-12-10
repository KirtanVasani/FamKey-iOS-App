import Foundation

/// The main thing the current person can do with a car right now.
enum CarAction: Equatable, Sendable {
    case take
    case giveBack
    case unavailable(String)
}
