import Foundation

enum CarStatus: String, Codable, Hashable, Sendable, CaseIterable {
    case available
    case inUse
    case reserved
    case inService
}
