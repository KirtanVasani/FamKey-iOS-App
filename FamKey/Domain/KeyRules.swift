import Foundation

/// Rules for moving a key.
/// - A key on a fixed place can be picked up by anyone.
/// - A key with a person can be moved by that person or by an admin.
enum KeyRules {
    static func canHandOff(_ key: CarKey, by member: Member) -> Bool {
        switch key.holder {
        case .place:
            return true
        case .member(let id):
            return id == member.id || member.isAdmin
        }
    }

    static func checkCanHandOff(_ key: CarKey, by member: Member, to newHolder: KeyHolder) throws {
        guard canHandOff(key, by: member) else { throw FamKeyError.keyNotHeldByYou }
        guard key.holder != newHolder else { throw FamKeyError.keyAlreadyThere }
    }
}
