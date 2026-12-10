import Foundation

/// What must be true before someone can delete their account.
enum AccountDeletionRules {
    /// A car or key left with a deleted person would show "With a family member" forever, and nobody could
    /// return it. So they hand those back first.
    static func validate(isDrivingACar: Bool, isHoldingAKey: Bool) throws {
        if isDrivingACar { throw FamKeyError.returnCarBeforeDeleting }
        if isHoldingAKey { throw FamKeyError.handOffKeysBeforeDeleting }
    }
}
