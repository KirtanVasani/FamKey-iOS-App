import FirebaseAuth
import Foundation

/// TEMPORARY, while SMS isn't set up. Firebase can't sign in with a phone number without an SMS,
/// so each number gets its own Firebase email-and-password account instead:
/// "+919876543210" becomes 919876543210@phone.famkey.invalid. No email is ever sent.
///
/// This proves nothing about who is typing (the password is worked out from the number), exactly
/// like the 0000 code. When real SMS is switched on, `signIn(with:currentHouseholdID:)` moves each
/// of these accounts onto the phone number and removes the password, so families carry over.
extension FirestoreBackend: NumberOnlySignIn {
    static let numberOnlyDomain = "phone.famkey.invalid"

    static func numberOnlyEmail(for phoneNumber: String) -> String {
        phoneNumber.filter(\.isNumber) + "@" + numberOnlyDomain
    }

    static func numberOnlyPassword(for phoneNumber: String) -> String {
        "famkey-number-only-" + phoneNumber.filter(\.isNumber)
    }

    /// "+919876543210" for an account made by `signIn(phoneNumber:)`, otherwise nil.
    static func phoneNumber(fromNumberOnlyEmail email: String?) -> String? {
        guard let email, email.hasSuffix("@" + numberOnlyDomain) else { return nil }
        let digits = email.prefix { $0 != "@" }
        guard !digits.isEmpty, digits.allSatisfy(\.isNumber) else { return nil }
        return "+" + digits
    }

    func signIn(phoneNumber: String, currentHouseholdID: String?) async throws -> RestoredSession? {
        let email = Self.numberOnlyEmail(for: phoneNumber)
        let password = Self.numberOnlyPassword(for: phoneNumber)
        do {
            if let currentHouseholdID {
                // Adding a number to the account already in a family on this phone (it joined without one).
                guard let user = auth.currentUser else { throw FamKeyError.signInFailed }
                do {
                    _ = try await user.link(with: EmailAuthProvider.credential(withEmail: email, password: password))
                } catch let error as NSError where error.code == AuthErrorCode.emailAlreadyInUse.rawValue
                    || error.code == AuthErrorCode.credentialAlreadyInUse.rawValue {
                    throw FamKeyError.phoneNumberInUse
                }
                try await userDocument(user.uid).setData(["householdId": currentHouseholdID])
                return nil
            }

            if let current = auth.currentUser, current.isAnonymous {
                // This phone's account from before numbers had their own accounts: the first number to
                // sign in takes it over, so a family made with it isn't lost.
                do {
                    _ = try await current.link(with: EmailAuthProvider.credential(withEmail: email, password: password))
                } catch let error as NSError where error.code == AuthErrorCode.emailAlreadyInUse.rawValue
                    || error.code == AuthErrorCode.credentialAlreadyInUse.rawValue {
                    try auth.signOut()  // this number already has its own account
                }
            } else if let current = auth.currentUser, Self.phoneNumber(fromNumberOnlyEmail: current.email) != phoneNumber {
                // A different number from the one signed in now: leave that account first.
                try auth.signOut()
            }
            if auth.currentUser == nil {
                try await signInOrCreate(email: email, password: password)
            }
            guard let uid = auth.currentUser?.uid else { throw FamKeyError.signInFailed }
            return try await restoredSession(for: uid)
        } catch let error as FamKeyError {
            throw error
        } catch {
            throw Self.friendly(error)
        }
    }

    private func signInOrCreate(email: String, password: String) async throws {
        do {
            _ = try await auth.signIn(withEmail: email, password: password)
        } catch let error as NSError where Self.isUnknownAccount(error) {
            do {
                _ = try await auth.createUser(withEmail: email, password: password)
            } catch let error as NSError where error.code == AuthErrorCode.emailAlreadyInUse.rawValue {
                // The account exists but the password didn't match, e.g. after real SMS took over.
                throw FamKeyError.signInFailed
            }
        }
    }

    /// Firebase reports a missing account as "user not found", or as "invalid credential" when
    /// it's set to not reveal which emails exist.
    private static func isUnknownAccount(_ error: NSError) -> Bool {
        error.code == AuthErrorCode.userNotFound.rawValue
            || error.code == AuthErrorCode.invalidCredential.rawValue
            || error.code == AuthErrorCode.wrongPassword.rawValue
    }

    /// When real SMS is on: if this number was used while SMS was off, sign in to that account and
    /// put the verified phone number on it, so its family comes along. Returns false if there is none.
    func moveNumberOnlyAccount(to credential: PhoneAuthCredential, phoneNumber: String) async throws -> Bool {
        let email = Self.numberOnlyEmail(for: phoneNumber)
        let password = Self.numberOnlyPassword(for: phoneNumber)
        do {
            _ = try await auth.signIn(withEmail: email, password: password)
        } catch {
            // No such account (or it was already moved): carry on with the normal phone sign-in.
            // A failed sign-in leaves whoever was signed in as they were.
            return false
        }
        guard let user = auth.currentUser else { return false }
        _ = try await user.link(with: credential)
        // The password was worked out from the number, so it must not keep working.
        _ = try await user.unlink(fromProvider: EmailAuthProviderID)
        return true
    }
}
