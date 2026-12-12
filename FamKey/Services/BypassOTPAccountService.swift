import Foundation

/// TEMPORARY: lets people sign in with the fixed code 0000 while real SMS isn't set up.
/// No SMS is sent and Firebase never sees the phone number: the person stays on this phone's
/// anonymous Firebase account, and the number is only remembered on this phone.
///
/// What doesn't work while this is on:
/// - Anyone can type any number, so it proves nothing about who the person is.
/// - Reinstalling the app or changing phones does not bring the family back.
/// - Logging out keeps this phone's Firebase account, so signing in again (any number, 0000)
///   comes back to the same family on this phone.
///
/// To switch to real SMS, set `FirebaseSetup.usesOTPBypass` to false.
struct BypassOTPAccountService: AccountService {
    static let code = "0000"
    private static let verificationID = "otp-bypass"
    private static let numberKey = "otpBypass.phoneNumber"

    /// The real account service. Account deletion still goes through it.
    let wrapped: any AccountService
    let defaults: UserDefaults

    init(wrapping wrapped: any AccountService, defaults: UserDefaults = .standard) {
        self.wrapped = wrapped
        self.defaults = defaults
    }

    var codeLength: Int { Self.code.count }

    func signedInPhoneNumber() async -> String? {
        defaults.string(forKey: Self.numberKey)
    }

    /// Sends nothing. The number was already checked by the sign-in screen.
    func sendCode(to phoneNumber: String) async throws -> String {
        defaults.set(phoneNumber, forKey: Self.pendingKey)
        return Self.verificationID
    }

    func signIn(with verification: PhoneVerification, currentHouseholdID: String?) async throws -> RestoredSession? {
        guard verification.verificationID == Self.verificationID, verification.code == Self.code else {
            throw FamKeyError.wrongCode
        }
        if let number = defaults.string(forKey: Self.pendingKey) {
            defaults.set(number, forKey: Self.numberKey)
        }
        // Without a real sign-in, only this phone's own account can be found again (after logging out).
        guard currentHouseholdID == nil else { return nil }
        return try await wrapped.sessionForCurrentAccount()
    }

    func deleteAccount(member: Member, verification: PhoneVerification?) async throws {
        if let verification, verification.code != Self.code { throw FamKeyError.wrongCode }
        // The Firebase account is still anonymous, so it needs no SMS to delete.
        try await wrapped.deleteAccount(member: member, verification: nil)
        defaults.removeObject(forKey: Self.numberKey)
        defaults.removeObject(forKey: Self.pendingKey)
    }

    /// Forgets the number but keeps the Firebase account, so the family can be found again on this phone.
    func signOut() async throws {
        defaults.removeObject(forKey: Self.numberKey)
        defaults.removeObject(forKey: Self.pendingKey)
    }

    func sessionForCurrentAccount() async throws -> RestoredSession? {
        try await wrapped.sessionForCurrentAccount()
    }

    private static let pendingKey = "otpBypass.pendingNumber"
}
