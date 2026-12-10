import Foundation

/// What Sign in with Apple hands back, already unpacked from AuthenticationServices.
struct AppleCredential: Sendable {
    /// The signed token from Apple that proves who the person is.
    let idToken: String
    /// The random value whose hash was sent with the request. Firebase checks they match,
    /// so a stolen token can't be replayed.
    let rawNonce: String
    /// Only sent the very first time someone signs in to the app.
    let fullName: PersonNameComponents?
    /// A one-time code from Apple. Needed when deleting an account, to cancel the app's access to the Apple ID.
    var authorizationCode: String? = nil
}

/// A family membership found for an account, for example after reinstalling the app.
struct RestoredSession: Equatable, Sendable {
    let household: Household
    let member: Member
}

/// The person's account on this phone.
protocol AccountService: Sendable {
    /// True when this phone's account is tied to an Apple ID.
    func isSignedInWithApple() async -> Bool

    /// Ties the account to an Apple ID.
    /// - If this phone's account isn't tied to an Apple ID yet, the Apple ID is added to it, so nothing changes for the family.
    /// - If the Apple ID already has a FamKey account (reinstall, new phone) and the person hasn't joined
    ///   a family on this phone yet, the phone switches to that account and its family is returned.
    /// - Parameter currentHouseholdID: The family the person is in on this phone, if any.
    func signInWithApple(_ credential: AppleCredential, currentHouseholdID: String?) async throws -> RestoredSession?

    /// Deletes the person's account and data: their membership, bookings and sign-in. If they are the last
    /// person in the family, the family's cars, keys and history go too. Can't be undone.
    /// - Parameter apple: A fresh Sign in with Apple. Required when the account is tied to an Apple ID.
    /// - Throws: `returnCarBeforeDeleting` or `handOffKeysBeforeDeleting` while the person still has a car or key.
    func deleteAccount(member: Member, apple: AppleCredential?) async throws
}
