import Foundation

/// A code the person typed from the SMS, plus the ID Firebase gave back when the SMS was sent.
/// Together they prove the person owns the phone number.
struct PhoneVerification: Sendable, Equatable {
    let verificationID: String
    let code: String
    /// The number the code was sent to, in international format.
    var phoneNumber: String? = nil
}

/// A family membership found for an account, for example after reinstalling the app.
struct RestoredSession: Equatable, Sendable {
    let household: Household
    let member: Member
}

/// The person's account on this phone.
protocol AccountService: Sendable {
    /// The phone number this account is tied to, in international format (+919876543210), or nil.
    func signedInPhoneNumber() async -> String?

    /// How many digits the code has. Firebase SMS codes have 6.
    var codeLength: Int { get }

    /// Sends a code by SMS.
    /// - Parameter phoneNumber: International format, for example +919876543210.
    /// - Returns: The verification ID to pass back with the code.
    func sendCode(to phoneNumber: String) async throws -> String

    /// Ties the account to a phone number.
    /// - If this phone's account isn't tied to a number yet, the number is added to it, so nothing changes for the family.
    /// - If the number already has a FamKey account (reinstall, new phone) and the person hasn't joined
    ///   a family on this phone yet, the phone switches to that account and its family is returned.
    /// - Parameter currentHouseholdID: The family the person is in on this phone, if any.
    func signIn(with verification: PhoneVerification, currentHouseholdID: String?) async throws -> RestoredSession?

    /// Deletes the person's account and data: their membership, bookings and sign-in. If they are the last
    /// person in the family, the family's cars, keys and history go too. Can't be undone.
    /// - Parameter verification: A fresh SMS code. Required when the account is tied to a phone number.
    /// - Throws: `returnCarBeforeDeleting` or `handOffKeysBeforeDeleting` while the person still has a car or key.
    func deleteAccount(member: Member, verification: PhoneVerification?) async throws

    /// Signs out on this phone. The family and its data stay; signing in again with the same number brings them back.
    func signOut() async throws

    /// The family the account on this phone belongs to, if it is still a member.
    func sessionForCurrentAccount() async throws -> RestoredSession?

    // MARK: Google

    /// How this account signs in, for the Profile screen. Nil when it isn't signed in.
    func signedInAccount() async -> SignedInAccount?

    /// Signs in with the Google account the person picked. Works like phone sign-in:
    /// - If this phone's account has no Google account yet, the Google account is added to it, keeping its family.
    /// - If the Google account already has a FamKey account and nobody has joined a family on this phone,
    ///   the phone switches to it and its family is returned.
    /// - Parameter currentHouseholdID: The family the person is in on this phone, if any.
    func signIn(withGoogle tokens: GoogleTokens, currentHouseholdID: String?) async throws -> RestoredSession?

    /// Firebase only deletes an account that signed in recently; picking the Google account again proves that.
    func reauthenticate(withGoogle tokens: GoogleTokens) async throws

    // MARK: Email and password

    /// Signs in to an existing email account.
    /// - Returns: Its family, or nil if it hasn't joined or created one yet.
    func signIn(email: String, password: String) async throws -> RestoredSession?

    /// Makes a new email account. When `currentHouseholdID` is set (or this phone has an account that
    /// hasn't got an email yet), the email is added to the account on this phone instead, keeping its family.
    func createAccount(email: String, password: String, currentHouseholdID: String?) async throws -> RestoredSession?

    /// Emails a link to choose a new password. Free; sent by Firebase.
    func sendPasswordReset(to email: String) async throws

    /// Firebase only deletes an account that signed in recently; typing the password again proves that.
    func reauthenticate(password: String) async throws
}

/// How the person signed in.
enum SignedInAccount: Equatable, Sendable {
    case google(email: String)
    case email(String)
    case phone(String)

    var isGoogle: Bool { if case .google = self { true } else { false } }
}

extension AccountService {
    var codeLength: Int { PhoneNumber.codeLength }

    func signedInAccount() async -> SignedInAccount? {
        await signedInPhoneNumber().map(SignedInAccount.phone)
    }

    func signIn(withGoogle tokens: GoogleTokens, currentHouseholdID: String?) async throws -> RestoredSession? {
        throw FamKeyError.signInUnavailable
    }

    func reauthenticate(withGoogle tokens: GoogleTokens) async throws {}

    func signIn(email: String, password: String) async throws -> RestoredSession? {
        throw FamKeyError.signInUnavailable
    }

    func createAccount(email: String, password: String, currentHouseholdID: String?) async throws -> RestoredSession? {
        throw FamKeyError.signInUnavailable
    }

    func sendPasswordReset(to email: String) async throws {
        throw FamKeyError.signInUnavailable
    }

    func reauthenticate(password: String) async throws {}
}
