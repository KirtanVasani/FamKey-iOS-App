import FirebaseAuth
import Foundation

extension FirestoreBackend {
    func signedInAccount() async -> SignedInAccount? {
        guard let user = auth.currentUser else { return nil }
        if let google = user.providerData.first(where: { $0.providerID == GoogleAuthProviderID }) {
            return .google(email: google.email ?? user.email ?? "Google account")
        }
        if let email = Self.realEmail(of: user) {
            return .email(email)
        }
        return await signedInPhoneNumber().map(SignedInAccount.phone)
    }

    func signIn(withGoogle tokens: GoogleTokens, currentHouseholdID: String?) async throws -> RestoredSession? {
        let credential = GoogleAuthProvider.credential(withIDToken: tokens.idToken, accessToken: tokens.accessToken)
        do {
            if let user = auth.currentUser, !Self.hasGoogle(user) {
                do {
                    // Add Google to this phone's account (anonymous, or a number from the 0000 days).
                    // The user ID stays the same, so the family stays.
                    _ = try await user.link(with: credential)
                } catch let error as NSError where error.code == AuthErrorCode.credentialAlreadyInUse.rawValue {
                    // This Google account already has its own FamKey account.
                    guard currentHouseholdID == nil else { throw FamKeyError.googleAccountInUse }
                    let updated = error.userInfo[AuthErrorUserInfoUpdatedCredentialKey] as? AuthCredential ?? credential
                    try auth.signOut()
                    _ = try await auth.signIn(with: updated)
                }
            } else {
                // Nobody signed in, or another Google account: sign in as this one.
                if auth.currentUser != nil { try auth.signOut() }
                _ = try await auth.signIn(with: credential)
            }

            guard let uid = auth.currentUser?.uid else { throw FamKeyError.signInFailed }
            if let currentHouseholdID {
                try await userDocument(uid).setData(["householdId": currentHouseholdID])
                return nil
            }
            return try await restoredSession(for: uid)
        } catch let error as FamKeyError {
            throw error
        } catch {
            throw Self.friendly(error)
        }
    }

    func reauthenticate(withGoogle tokens: GoogleTokens) async throws {
        guard let user = auth.currentUser else { throw FamKeyError.signInFailed }
        let credential = GoogleAuthProvider.credential(withIDToken: tokens.idToken, accessToken: tokens.accessToken)
        do {
            _ = try await user.reauthenticate(with: credential)
        } catch let error as NSError where error.code == AuthErrorCode.userMismatch.rawValue {
            throw FamKeyError.googleAccountMismatch
        } catch {
            throw Self.friendly(error)
        }
    }

    private static func hasGoogle(_ user: User) -> Bool {
        user.providerData.contains { $0.providerID == GoogleAuthProviderID }
    }
}
