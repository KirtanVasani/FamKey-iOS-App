import FirebaseAuth
import Foundation
import Testing
@testable import FamKey

/// Google sign-in against the Auth emulator, which accepts a plain JSON "ID token" instead of a real
/// one from Google. Skipped unless FAMKEY_EMULATOR=1.
@Suite(.enabled(if: Emulator.isEnabled), .serialized)
struct GoogleSignInEmulatorTests {
    private func tokens(_ email: String) -> GoogleTokens {
        let sub = String(email.prefix { $0 != "@" })
        return GoogleTokens(idToken: #"{"sub": "\#(sub)", "email": "\#(email)", "email_verified": true}"#, accessToken: "")
    }

    private func uniqueEmail() -> String { "person\(Int.random(in: 1_000_000...9_999_999))@gmail.com" }

    @Test func eachGoogleAccountHasItsOwnFamily() async throws {
        let mine = uniqueEmail()
        let phone = try Emulator.person()
        #expect(try await phone.signIn(withGoogle: tokens(mine), currentHouseholdID: nil) == nil)
        let (household, member) = try await phone.createHousehold(name: "Vasanis", adminName: "Kirtan")
        #expect(await phone.signedInAccount() == .google(email: mine))

        try await phone.signOut()
        #expect(try await phone.signIn(withGoogle: tokens(uniqueEmail()), currentHouseholdID: nil) == nil)
        #expect(try await phone.currentUserID() != member.id)

        let newPhone = try Emulator.person()
        let restored = try await newPhone.signIn(withGoogle: tokens(mine), currentHouseholdID: nil)
        #expect(restored?.household.id == household.id)
        #expect(restored?.member.id == member.id)
    }

    @Test func connectingGoogleKeepsAnExistingFamily() async throws {
        let phone = try Emulator.person()
        _ = try await phone.signIn(phoneNumber: "+9198" + String(Int.random(in: 10_000_000...99_999_999)), currentHouseholdID: nil)
        let (household, member) = try await phone.createHousehold(name: "Family", adminName: "Dad")

        let email = uniqueEmail()
        #expect(try await phone.signIn(withGoogle: tokens(email), currentHouseholdID: household.id) == nil)
        #expect(try await phone.currentUserID() == member.id)

        let newPhone = try Emulator.person()
        let restored = try await newPhone.signIn(withGoogle: tokens(email), currentHouseholdID: nil)
        #expect(restored?.member.id == member.id)
    }

    @Test func aGoogleAccountWithAFamilyCantBeAddedToAnother() async throws {
        let email = uniqueEmail()
        let first = try Emulator.person()
        _ = try await first.signIn(withGoogle: tokens(email), currentHouseholdID: nil)
        _ = try await first.createHousehold(name: "One", adminName: "A")

        let second = try Emulator.person()
        let (other, _) = try await second.createHousehold(name: "Two", adminName: "B")
        await #expect(throws: FamKeyError.googleAccountInUse) {
            _ = try await second.signIn(withGoogle: tokens(email), currentHouseholdID: other.id)
        }
    }

    @Test func googleAccountsCanBeDeleted() async throws {
        let email = uniqueEmail()
        let phone = try Emulator.person()
        _ = try await phone.signIn(withGoogle: tokens(email), currentHouseholdID: nil)
        let (_, member) = try await phone.createHousehold(name: "Family", adminName: "Dad")
        try await phone.reauthenticate(withGoogle: tokens(email))
        try await phone.deleteAccount(member: member, verification: nil)
        #expect(await phone.signedInAccount() == nil)
    }
}
