import FirebaseAuth
import FirebaseFirestore
import Foundation

extension FirestoreBackend: AccountService {
    /// `users/{uid}` remembers which family an account belongs to, so it can be found again after a reinstall.
    func userDocument(_ uid: String) -> DocumentReference { db.collection("users").document(uid) }

    func isSignedInWithApple() async -> Bool {
        auth.currentUser?.providerData.contains { $0.providerID == "apple.com" } ?? false
    }

    func signInWithApple(_ apple: AppleCredential, currentHouseholdID: String?) async throws -> RestoredSession? {
        let credential = OAuthProvider.appleCredential(
            withIDToken: apple.idToken, rawNonce: apple.rawNonce, fullName: apple.fullName
        )
        do {
            if let user = auth.currentUser, user.isAnonymous {
                do {
                    // Add the Apple ID to this phone's account. The user ID stays the same.
                    _ = try await user.link(with: credential)
                } catch let error as NSError where error.code == AuthErrorCode.credentialAlreadyInUse.rawValue {
                    // This Apple ID already has a FamKey account. Switching would lose the family joined on
                    // this phone, so only switch while the person hasn't joined one yet.
                    guard currentHouseholdID == nil else { throw FamKeyError.appleIDInUse }
                    // Apple tokens work once, so Firebase hands back a fresh credential to sign in with.
                    let updated = error.userInfo[AuthErrorUserInfoUpdatedCredentialKey] as? AuthCredential ?? credential
                    _ = try await auth.signIn(with: updated)
                }
            } else if auth.currentUser == nil || currentHouseholdID == nil {
                _ = try await auth.signIn(with: credential)
            }

            guard let uid = auth.currentUser?.uid else { throw FamKeyError.appleSignInFailed }
            if let currentHouseholdID {
                try await userDocument(uid).setData(["householdId": currentHouseholdID])
                return nil
            }
            return try await restoredSession(for: uid)
        } catch {
            throw Self.friendly(error)
        }
    }

    /// The family this account belongs to, if it is still a member.
    private func restoredSession(for uid: String) async throws -> RestoredSession? {
        guard let householdID = try await userDocument(uid).getDocument().data()?["householdId"] as? String else {
            return nil
        }
        let memberSnapshot = try await members(householdID).document(uid).getDocument()
        guard memberSnapshot.exists,
              let member = FirestoreFields.member(memberSnapshot, householdID: householdID),
              let household = FirestoreFields.household(try await household(householdID).getDocument())
        else { return nil }
        return RestoredSession(household: household, member: member)
    }
}
