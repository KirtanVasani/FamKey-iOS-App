import Foundation
import Testing
@testable import FamKey

/// Email and password against the Auth emulator. Skipped unless FAMKEY_EMULATOR=1.
@Suite(.enabled(if: Emulator.isEnabled), .serialized)
struct EmailSignInEmulatorTests {
    private func uniqueEmail() -> String { "person\(Int.random(in: 1_000_000...9_999_999))@example.com" }

    @Test func eachEmailHasItsOwnFamily() async throws {
        let mine = uniqueEmail()
        let phone = try Emulator.person()
        #expect(try await phone.createAccount(email: mine, password: "secret1", currentHouseholdID: nil) == nil)
        let (household, member) = try await phone.createHousehold(name: "Vasanis", adminName: "Kirtan")
        #expect(await phone.signedInAccount() == .email(mine))

        try await phone.signOut()
        #expect(try await phone.createAccount(email: uniqueEmail(), password: "secret1", currentHouseholdID: nil) == nil)
        #expect(try await phone.currentUserID() != member.id)

        let newPhone = try Emulator.person()
        let restored = try await newPhone.signIn(email: mine.uppercased(), password: "secret1")
        #expect(restored?.household.id == household.id)
        #expect(restored?.member.id == member.id)
    }

    @Test func wrongPasswordAndTakenEmailAreExplained() async throws {
        let email = uniqueEmail()
        let phone = try Emulator.person()
        _ = try await phone.createAccount(email: email, password: "secret1", currentHouseholdID: nil)

        let other = try Emulator.person()
        await #expect(throws: FamKeyError.wrongEmailOrPassword) {
            _ = try await other.signIn(email: email, password: "wrong12")
        }
        await #expect(throws: FamKeyError.emailInUse) {
            _ = try await other.createAccount(email: email, password: "secret1", currentHouseholdID: nil)
        }
        await #expect(throws: FamKeyError.weakPassword) {
            _ = try await other.createAccount(email: uniqueEmail(), password: "123", currentHouseholdID: nil)
        }
    }

    @Test func addingAnEmailKeepsTheFamily() async throws {
        let phone = try Emulator.person()
        let (household, member) = try await phone.createHousehold(name: "Family", adminName: "Dad")  // anonymous
        let email = uniqueEmail()
        #expect(try await phone.createAccount(email: email, password: "secret1", currentHouseholdID: household.id) == nil)
        #expect(try await phone.currentUserID() == member.id)

        let newPhone = try Emulator.person()
        let restored = try await newPhone.signIn(email: email, password: "secret1")
        #expect(restored?.member.id == member.id)
    }

    @Test func resetEmailAndDeletion() async throws {
        let email = uniqueEmail()
        let phone = try Emulator.person()
        _ = try await phone.createAccount(email: email, password: "secret1", currentHouseholdID: nil)
        try await phone.sendPasswordReset(to: email)
        let (_, member) = try await phone.createHousehold(name: "Family", adminName: "Dad")

        await #expect(throws: FamKeyError.wrongEmailOrPassword) {
            try await phone.reauthenticate(password: "wrong12")
        }
        try await phone.reauthenticate(password: "secret1")
        try await phone.deleteAccount(member: member, verification: nil)
        #expect(await phone.signedInAccount() == nil)
    }
}
