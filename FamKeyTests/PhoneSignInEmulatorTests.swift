import FirebaseAuth
import FirebaseFirestore
import Foundation
import Testing
@testable import FamKey

/// Phone sign-in against the Auth and Firestore emulators. The Auth emulator sends no real SMS: it
/// keeps each code, and the test reads it back over HTTP. Skipped unless FAMKEY_EMULATOR=1.
@Suite(.enabled(if: Emulator.isEnabled), .serialized)
struct PhoneSignInEmulatorTests {
    private struct Codes: Decodable {
        struct Entry: Decodable { let sessionInfo: String; let code: String }
        let verificationCodes: [Entry]
    }

    private func uniqueNumber() -> String { "+1555" + String(Int.random(in: 1_000_000...9_999_999)) }

    /// Sends a code to `number` from this phone and reads it back from the emulator.
    private func verification(_ phone: FirestoreBackend, number: String) async throws -> PhoneVerification {
        // No reCAPTCHA or push check in tests.
        phone.auth.settings?.isAppVerificationDisabledForTesting = true
        let verificationID = try await phone.sendCode(to: number)
        let url = try #require(URL(string: "http://127.0.0.1:9099/emulator/v1/projects/demo-famkey/verificationCodes"))
        let (data, _) = try await URLSession.shared.data(from: url)
        let codes = try JSONDecoder().decode(Codes.self, from: data)
        let code = try #require(codes.verificationCodes.first { $0.sessionInfo == verificationID }?.code)
        return PhoneVerification(verificationID: verificationID, code: code)
    }

    @Test func linkingKeepsTheSameAccount() async throws {
        let dad = try Emulator.person()
        let (household, member) = try await dad.createHousehold(name: "Family", adminName: "Dad")
        #expect(await dad.signedInPhoneNumber() == nil)

        let number = uniqueNumber()
        let restored = try await dad.signIn(with: verification(dad, number: number), currentHouseholdID: household.id)

        #expect(restored == nil)
        #expect(await dad.signedInPhoneNumber() == number)
        #expect(try await dad.currentUserID() == member.id)
    }

    @Test func newPhoneGetsTheFamilyBack() async throws {
        let number = uniqueNumber()
        let oldPhone = try Emulator.person()
        let (household, member) = try await oldPhone.createHousehold(name: "Family", adminName: "Dad")
        _ = try await oldPhone.signIn(with: verification(oldPhone, number: number), currentHouseholdID: household.id)

        let newPhone = try Emulator.person()
        _ = try await newPhone.currentUserID()  // a fresh anonymous account, like a reinstall
        let restored = try await newPhone.signIn(with: verification(newPhone, number: number), currentHouseholdID: nil)

        #expect(restored?.household.id == household.id)
        #expect(restored?.member.id == member.id)
        #expect(restored?.member.role == .admin)
        #expect(try await newPhone.currentUserID() == member.id)
    }

    @Test func signedInBeforeJoiningIsFoundToo() async throws {
        let number = uniqueNumber()
        let dad = try Emulator.person()
        let (household, _) = try await dad.createHousehold(name: "Family", adminName: "Dad")

        // Mom signs in first (the normal onboarding order), then joins.
        let mom = try Emulator.person()
        #expect(try await mom.signIn(with: verification(mom, number: number), currentHouseholdID: nil) == nil)
        let (_, momMember) = try await mom.joinHousehold(inviteCode: household.inviteCode, displayName: "Mom")

        let momsNewPhone = try Emulator.person()
        let restored = try await momsNewPhone.signIn(with: verification(momsNewPhone, number: number), currentHouseholdID: nil)
        #expect(restored?.member.id == momMember.id)
        #expect(restored?.member.displayName == "Mom")
    }

    @Test func leavingForgetsTheFamily() async throws {
        let number = uniqueNumber()
        let dad = try Emulator.person()
        let (household, _) = try await dad.createHousehold(name: "Family", adminName: "Dad")
        let mom = try Emulator.person()
        _ = try await mom.signIn(with: verification(mom, number: number), currentHouseholdID: nil)
        let (_, momMember) = try await mom.joinHousehold(inviteCode: household.inviteCode, displayName: "Mom")
        try await mom.leaveHousehold(member: momMember)

        let momsNewPhone = try Emulator.person()
        #expect(try await momsNewPhone.signIn(with: verification(momsNewPhone, number: number), currentHouseholdID: nil) == nil)
    }

    @Test func numberInUseIsRefusedWhileInAFamily() async throws {
        let number = uniqueNumber()
        let dad = try Emulator.person()
        let (household, _) = try await dad.createHousehold(name: "Family", adminName: "Dad")
        _ = try await dad.signIn(with: verification(dad, number: number), currentHouseholdID: household.id)

        let otherPhone = try Emulator.person()
        let (otherHousehold, otherMember) = try await otherPhone.createHousehold(name: "Other", adminName: "X")
        let code = try await verification(otherPhone, number: number)
        await #expect(throws: FamKeyError.phoneNumberInUse) {
            _ = try await otherPhone.signIn(with: code, currentHouseholdID: otherHousehold.id)
        }
        // Still the same account, still in its family.
        #expect(try await otherPhone.currentUserID() == otherMember.id)
    }

    @Test func wrongCodeIsRefused() async throws {
        let phone = try Emulator.person()
        _ = try await phone.currentUserID()
        let real = try await verification(phone, number: uniqueNumber())
        let wrong = PhoneVerification(verificationID: real.verificationID, code: real.code == "000000" ? "111111" : "000000")
        await #expect(throws: FamKeyError.wrongCode) {
            _ = try await phone.signIn(with: wrong, currentHouseholdID: nil)
        }
    }

    @Test func deletingAPhoneAccountNeedsACode() async throws {
        let number = uniqueNumber()
        let phone = try Emulator.person()
        let (household, member) = try await phone.createHousehold(name: "Solo", adminName: "Me")
        _ = try await phone.signIn(with: verification(phone, number: number), currentHouseholdID: household.id)

        await #expect(throws: FamKeyError.signInFailed) {
            try await phone.deleteAccount(member: member, verification: nil)
        }
        try await phone.deleteAccount(member: member, verification: verification(phone, number: number))
        #expect(phone.auth.currentUser == nil)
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

/// Signing in by number alone (0000, SMS off) against the Auth emulator.
@Suite(.enabled(if: Emulator.isEnabled), .serialized)
struct NumberOnlySignInEmulatorTests {
    private func uniqueNumber() -> String { "+9198" + String(Int.random(in: 10_000_000...99_999_999)) }

    @Test func eachNumberHasItsOwnFamily() async throws {
        let phone = try Emulator.person()
        let mine = uniqueNumber()

        #expect(try await phone.signIn(phoneNumber: mine, currentHouseholdID: nil) == nil)
        let (household, member) = try await phone.createHousehold(name: "Vasanis", adminName: "Kirtan")
        #expect(await phone.signedInPhoneNumber() == mine)

        // Log out, then someone else's number: a fresh account with no family.
        try await phone.signOut()
        let other = uniqueNumber()
        #expect(try await phone.signIn(phoneNumber: other, currentHouseholdID: nil) == nil)
        #expect(try await phone.currentUserID() != member.id)

        // Back to my number, even from another phone: my family again.
        let otherPhone = try Emulator.person()
        let restored = try await otherPhone.signIn(phoneNumber: mine, currentHouseholdID: nil)
        #expect(restored?.household.id == household.id)
        #expect(restored?.member.id == member.id)
    }

    @Test func existingFamilyOnThisPhoneIsKeptByTheFirstNumber() async throws {
        let phone = try Emulator.person()
        let (household, member) = try await phone.createHousehold(name: "Family", adminName: "Dad")  // anonymous, as before
        let restored = try await phone.signIn(phoneNumber: uniqueNumber(), currentHouseholdID: nil)
        #expect(restored?.household.id == household.id)
        #expect(try await phone.currentUserID() == member.id)
    }

    @Test func numberOnlyAccountsCanBeDeleted() async throws {
        let phone = try Emulator.person()
        _ = try await phone.signIn(phoneNumber: uniqueNumber(), currentHouseholdID: nil)
        let (_, member) = try await phone.createHousehold(name: "Family", adminName: "Dad")
        try await phone.deleteAccount(member: member, verification: nil)
        #expect(await phone.signedInPhoneNumber() == nil)
    }
}

extension PhoneSignInEmulatorTests {
    /// When SMS is switched on, a family made with 0000 moves onto the verified number.
    @Test func realSMSTakesOverANumberOnlyAccount() async throws {
        let number = uniqueNumber()
        let before = try Emulator.person()
        _ = try await before.signIn(phoneNumber: number, currentHouseholdID: nil)
        let (household, member) = try await before.createHousehold(name: "Family", adminName: "Dad")

        let after = try Emulator.person()
        let sms = try await verification(after, number: number)
        let restored = try await after.signIn(
            with: PhoneVerification(verificationID: sms.verificationID, code: sms.code, phoneNumber: number),
            currentHouseholdID: nil
        )

        #expect(restored?.household.id == household.id)
        #expect(try await after.currentUserID() == member.id)
        #expect(await after.signedInPhoneNumber() == number)
        // The worked-out password no longer opens the account.
        let again = try Emulator.person()
        #expect(try await again.moveNumberOnlyAccount(
            to: PhoneAuthProvider.provider(auth: again.auth).credential(withVerificationID: "x", verificationCode: "1"),
            phoneNumber: number
        ) == false)
    }
}
