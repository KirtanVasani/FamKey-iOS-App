import Foundation

/// A code the person typed from the SMS, plus the ID Firebase gave back when the SMS was sent.
/// Together they prove the person owns the phone number.
struct PhoneVerification: Sendable, Equatable {
    let verificationID: String
    let code: String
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
}

extension AccountService {
    var codeLength: Int { PhoneNumber.codeLength }
}
