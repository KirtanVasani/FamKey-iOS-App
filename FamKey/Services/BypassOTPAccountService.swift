import Foundation

/// TEMPORARY: sign in with the fixed code 0000 while real SMS isn't set up.
///
/// No SMS is sent, but each phone number still gets its own FamKey account (see
/// `FirestoreBackend+NumberOnlySignIn`). So your number opens your family, and any other number
/// is offered Join or Create, just as with real SMS. Logging out and signing in with another
/// number switches accounts.
///
/// What doesn't work while this is on: anyone can type any number with 0000, so it proves nothing
/// about who the person is. Fine for the family testing it; not for the App Store.
///
/// To switch to real SMS, set `FirebaseSetup.usesOTPBypass` to false. Accounts made here move onto
/// the real phone number the first time that number signs in with an SMS code.
struct BypassOTPAccountService: AccountService {
    static let code = "0000"
    private static let verificationID = "otp-bypass"

    /// The real account service, which also knows how to sign in by number alone.
    let wrapped: any NumberOnlySignIn
    private let pending = PendingNumber()

    init(wrapping wrapped: any NumberOnlySignIn) {
        self.wrapped = wrapped
    }

    var codeLength: Int { Self.code.count }

    func signedInPhoneNumber() async -> String? {
        await wrapped.signedInPhoneNumber()
    }

    /// Sends nothing. The number was already checked by the sign-in screen.
    func sendCode(to phoneNumber: String) async throws -> String {
        await pending.set(phoneNumber)
        return Self.verificationID
    }

    func signIn(with verification: PhoneVerification, currentHouseholdID: String?) async throws -> RestoredSession? {
        guard verification.verificationID == Self.verificationID, verification.code == Self.code else {
            throw FamKeyError.wrongCode
        }
        let sent = await pending.value
        guard let number = verification.phoneNumber ?? sent else { throw FamKeyError.signInFailed }
        return try await wrapped.signIn(phoneNumber: number, currentHouseholdID: currentHouseholdID)
    }

    func deleteAccount(member: Member, verification: PhoneVerification?) async throws {
        if let verification, verification.code != Self.code { throw FamKeyError.wrongCode }
        // Number-only accounts have no SMS to confirm with.
        try await wrapped.deleteAccount(member: member, verification: nil)
    }

    func signOut() async throws {
        try await wrapped.signOut()
    }

    func sessionForCurrentAccount() async throws -> RestoredSession? {
        try await wrapped.sessionForCurrentAccount()
    }

    // Google sign-in needs no SMS, so it goes straight to the real service.

    func signedInAccount() async -> SignedInAccount? {
        await wrapped.signedInAccount()
    }

    func signIn(withGoogle tokens: GoogleTokens, currentHouseholdID: String?) async throws -> RestoredSession? {
        try await wrapped.signIn(withGoogle: tokens, currentHouseholdID: currentHouseholdID)
    }

    func reauthenticate(withGoogle tokens: GoogleTokens) async throws {
        try await wrapped.reauthenticate(withGoogle: tokens)
    }

    func signIn(email: String, password: String) async throws -> RestoredSession? {
        try await wrapped.signIn(email: email, password: password)
    }

    func createAccount(email: String, password: String, currentHouseholdID: String?) async throws -> RestoredSession? {
        try await wrapped.createAccount(email: email, password: password, currentHouseholdID: currentHouseholdID)
    }

    func sendPasswordReset(to email: String) async throws {
        try await wrapped.sendPasswordReset(to: email)
    }

    func reauthenticate(password: String) async throws {
        try await wrapped.reauthenticate(password: password)
    }
}

/// The number the last "code" was sent to.
private actor PendingNumber {
    private(set) var value: String?
    func set(_ number: String) { value = number }
}
