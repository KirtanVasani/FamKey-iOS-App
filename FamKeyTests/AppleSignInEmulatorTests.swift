import FirebaseFirestore
import Foundation
import Testing
@testable import FamKey

/// Sign in with Apple against the Auth and Firestore emulators. The Auth emulator accepts unsigned
/// test tokens, so no real Apple ID is needed. Skipped unless FAMKEY_EMULATOR=1.
@Suite(.enabled(if: Emulator.isEnabled), .serialized)
struct AppleSignInEmulatorTests {
    /// An unsigned Apple ID token for the emulator. `sub` is Apple's stable ID for the person.
    private func appleCredential(sub: String) -> AppleCredential {
        let rawNonce = AppleNonce.make()
        let now = Int(Date().timeIntervalSince1970)
        let header: [String: Any] = ["alg": "none", "typ": "JWT"]
        let payload: [String: Any] = [
            "iss": "https://appleid.apple.com", "aud": "com.kirtanvasani.FamKey", "sub": sub,
            "email": "\(sub)@privaterelay.appleid.com", "iat": now, "exp": now + 3600,
            "nonce": AppleNonce.sha256(rawNonce),
        ]
        let token = [header, payload].map(base64URL).joined(separator: ".") + "."
        return AppleCredential(idToken: token, rawNonce: rawNonce, fullName: nil)
    }

    private func base64URL(_ object: [String: Any]) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: object)) ?? Data()
        return data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private func uniqueSub() -> String { "apple-" + UUID().uuidString }

    @Test func linkingKeepsTheSameAccount() async throws {
        let dad = try Emulator.person()
        let (household, member) = try await dad.createHousehold(name: "Family", adminName: "Dad")
        #expect(await !dad.isSignedInWithApple())

        let restored = try await dad.signInWithApple(appleCredential(sub: uniqueSub()), currentHouseholdID: household.id)

        #expect(restored == nil)
        #expect(await dad.isSignedInWithApple())
        #expect(try await dad.currentUserID() == member.id)
    }

    @Test func newPhoneGetsTheFamilyBack() async throws {
        let sub = uniqueSub()
        let oldPhone = try Emulator.person()
        let (household, member) = try await oldPhone.createHousehold(name: "Family", adminName: "Dad")
        _ = try await oldPhone.signInWithApple(appleCredential(sub: sub), currentHouseholdID: household.id)

        let newPhone = try Emulator.person()
        _ = try await newPhone.currentUserID()  // a fresh anonymous account, like a reinstall
        let restored = try await newPhone.signInWithApple(appleCredential(sub: sub), currentHouseholdID: nil)

        #expect(restored?.household.id == household.id)
        #expect(restored?.member.id == member.id)
        #expect(restored?.member.role == .admin)
        #expect(try await newPhone.currentUserID() == member.id)
    }

    @Test func linkedBeforeJoiningIsFoundToo() async throws {
        let sub = uniqueSub()
        let dad = try Emulator.person()
        let (household, _) = try await dad.createHousehold(name: "Family", adminName: "Dad")

        // Mom signs in with Apple first (the normal onboarding order), then joins.
        let mom = try Emulator.person()
        #expect(try await mom.signInWithApple(appleCredential(sub: sub), currentHouseholdID: nil) == nil)
        let (_, momMember) = try await mom.joinHousehold(inviteCode: household.inviteCode, displayName: "Mom")

        let momsNewPhone = try Emulator.person()
        let restored = try await momsNewPhone.signInWithApple(appleCredential(sub: sub), currentHouseholdID: nil)
        #expect(restored?.member.id == momMember.id)
        #expect(restored?.member.displayName == "Mom")
    }

    @Test func leavingForgetsTheFamily() async throws {
        let sub = uniqueSub()
        let dad = try Emulator.person()
        let (household, _) = try await dad.createHousehold(name: "Family", adminName: "Dad")
        let mom = try Emulator.person()
        _ = try await mom.signInWithApple(appleCredential(sub: sub), currentHouseholdID: nil)
        let (_, momMember) = try await mom.joinHousehold(inviteCode: household.inviteCode, displayName: "Mom")
        try await mom.leaveHousehold(member: momMember)

        let momsNewPhone = try Emulator.person()
        #expect(try await momsNewPhone.signInWithApple(appleCredential(sub: sub), currentHouseholdID: nil) == nil)
    }

    @Test func appleIDInUseIsRefusedWhileInAFamily() async throws {
        let sub = uniqueSub()
        let dad = try Emulator.person()
        let (household, _) = try await dad.createHousehold(name: "Family", adminName: "Dad")
        _ = try await dad.signInWithApple(appleCredential(sub: sub), currentHouseholdID: household.id)

        let otherPhone = try Emulator.person()
        let (otherHousehold, otherMember) = try await otherPhone.createHousehold(name: "Other", adminName: "X")
        await #expect(throws: FamKeyError.appleIDInUse) {
            _ = try await otherPhone.signInWithApple(appleCredential(sub: sub), currentHouseholdID: otherHousehold.id)
        }
        // Still the same account, still in its family.
        #expect(try await otherPhone.currentUserID() == otherMember.id)
    }

    @Test func cannotPointUserRecordAtSomeoneElsesFamily() async throws {
        let dad = try Emulator.person()
        let (household, _) = try await dad.createHousehold(name: "Family", adminName: "Dad")
        let outsider = try Emulator.person()
        let uid = try await outsider.currentUserID()
        await #expect(throws: (any Error).self) {
            try await outsider.userDocument(uid).setData(["householdId": household.id])
        }
    }
}
