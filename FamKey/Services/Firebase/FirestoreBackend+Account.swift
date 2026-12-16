import FirebaseAuth
import FirebaseFirestore
import Foundation

extension FirestoreBackend: AccountService {
    /// `users/{uid}` remembers which family an account belongs to, so it can be found again after a reinstall.
    func userDocument(_ uid: String) -> DocumentReference { db.collection("users").document(uid) }

    func signedInPhoneNumber() async -> String? {
        if let number = Self.phoneNumber(fromNumberOnlyEmail: auth.currentUser?.email) { return number }
        guard let user = auth.currentUser,
              user.providerData.contains(where: { $0.providerID == PhoneAuthProviderID })
        else { return nil }
        return user.phoneNumber
    }

    func sendCode(to phoneNumber: String) async throws -> String {
        do {
            // Firebase checks this is the real app before sending an SMS. Without push notifications
            // (free Apple developer team) it shows a short web check (reCAPTCHA) instead.
            return try await PhoneAuthProvider.provider(auth: auth).verifyPhoneNumber(phoneNumber, uiDelegate: nil)
        } catch {
            throw Self.friendly(error)
        }
    }

    func signIn(with verification: PhoneVerification, currentHouseholdID: String?) async throws -> RestoredSession? {
        let credential = PhoneAuthProvider.provider(auth: auth).credential(
            withVerificationID: verification.verificationID, verificationCode: verification.code
        )
        do {
            // This number was used while SMS was off (0000): move that account onto the phone number.
            if currentHouseholdID == nil, let number = verification.phoneNumber,
               try await moveNumberOnlyAccount(to: credential, phoneNumber: number) {
                guard let uid = auth.currentUser?.uid else { throw FamKeyError.signInFailed }
                return try await restoredSession(for: uid)
            }
            if let user = auth.currentUser, user.isAnonymous {
                do {
                    // Add the phone number to this phone's account. The user ID stays the same.
                    _ = try await user.link(with: credential)
                } catch let error as NSError where error.code == AuthErrorCode.credentialAlreadyInUse.rawValue {
                    // This number already has a FamKey account. Switching would lose the family joined on
                    // this phone, so only switch while the person hasn't joined one yet.
                    guard currentHouseholdID == nil else { throw FamKeyError.phoneNumberInUse }
                    // An SMS code works once, so Firebase hands back a fresh credential to sign in with.
                    let updated = error.userInfo[AuthErrorUserInfoUpdatedCredentialKey] as? AuthCredential ?? credential
                    _ = try await auth.signIn(with: updated)
                }
            } else if auth.currentUser == nil || currentHouseholdID == nil {
                _ = try await auth.signIn(with: credential)
            }

            guard let uid = auth.currentUser?.uid else { throw FamKeyError.signInFailed }
            if let currentHouseholdID {
                try await userDocument(uid).setData(["householdId": currentHouseholdID])
                return nil
            }
            return try await restoredSession(for: uid)
        } catch {
            throw Self.friendly(error)
        }
    }

    func signOut() async throws {
        do {
            try auth.signOut()
        } catch {
            throw Self.friendly(error)
        }
    }

    func sessionForCurrentAccount() async throws -> RestoredSession? {
        guard let uid = auth.currentUser?.uid else { return nil }
        do {
            return try await restoredSession(for: uid)
        } catch {
            throw Self.friendly(error)
        }
    }

    /// The family this account belongs to, if it is still a member.
    func restoredSession(for uid: String) async throws -> RestoredSession? {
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
