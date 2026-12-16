import FirebaseAuth
import Foundation

/// Email and password sign-in. Free and unlimited in Firebase; nothing is emailed except password resets.
extension FirestoreBackend {
    /// The account's own email, if it signs in with one. Accounts made for the 0000 phone code
    /// also use Email/Password behind the scenes, so those don't count.
    static func realEmail(of user: User) -> String? {
        guard user.providerData.contains(where: { $0.providerID == EmailAuthProviderID }),
              let email = user.email,
              phoneNumber(fromNumberOnlyEmail: email) == nil
        else { return nil }
        return email
    }

    func signIn(email: String, password: String) async throws -> RestoredSession? {
        let email = EmailAddress.cleaned(email)
        do {
            if auth.currentUser != nil { try auth.signOut() }
            _ = try await auth.signIn(withEmail: email, password: password)
            guard let uid = auth.currentUser?.uid else { throw FamKeyError.signInFailed }
            return try await restoredSession(for: uid)
        } catch {
            throw Self.emailFriendly(error)
        }
    }

    func createAccount(email: String, password: String, currentHouseholdID: String?) async throws -> RestoredSession? {
        let email = EmailAddress.cleaned(email)
        do {
            if let user = auth.currentUser, currentHouseholdID != nil || user.isAnonymous {
                // Add the email to the account on this phone. The user ID stays, so the family stays.
                _ = try await user.link(with: EmailAuthProvider.credential(withEmail: email, password: password))
            } else {
                if auth.currentUser != nil { try auth.signOut() }
                _ = try await auth.createUser(withEmail: email, password: password)
            }
            guard let uid = auth.currentUser?.uid else { throw FamKeyError.signInFailed }
            if let currentHouseholdID {
                try await userDocument(uid).setData(["householdId": currentHouseholdID])
                return nil
            }
            return try await restoredSession(for: uid)
        } catch {
            throw Self.emailFriendly(error)
        }
    }

    func sendPasswordReset(to email: String) async throws {
        do {
            try await auth.sendPasswordReset(withEmail: EmailAddress.cleaned(email))
        } catch {
            throw Self.emailFriendly(error)
        }
    }

    func reauthenticate(password: String) async throws {
        guard let user = auth.currentUser, let email = Self.realEmail(of: user) else { throw FamKeyError.signInFailed }
        do {
            _ = try await user.reauthenticate(with: EmailAuthProvider.credential(withEmail: email, password: password))
        } catch {
            throw Self.emailFriendly(error)
        }
    }

    /// Firebase's email errors in plain words. Wrong password and unknown email read the same,
    /// so nobody can find out which emails have accounts.
    private static func emailFriendly(_ error: Error) -> Error {
        if error is FamKeyError { return error }
        let nsError = error as NSError
        guard nsError.domain == AuthErrorDomain, let code = AuthErrorCode(rawValue: nsError.code) else {
            return friendly(error)
        }
        switch code {
        case .wrongPassword, .userNotFound, .invalidCredential: return FamKeyError.wrongEmailOrPassword
        case .emailAlreadyInUse, .credentialAlreadyInUse, .providerAlreadyLinked: return FamKeyError.emailInUse
        case .invalidEmail, .invalidRecipientEmail: return FamKeyError.invalidEmail
        case .weakPassword: return FamKeyError.weakPassword
        default: return friendly(error)
        }
    }
}
