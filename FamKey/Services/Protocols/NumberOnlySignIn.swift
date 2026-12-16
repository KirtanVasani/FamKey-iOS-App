import Foundation

/// TEMPORARY, while SMS isn't set up: an account per phone number without sending a code.
/// Used only by `BypassOTPAccountService`.
protocol NumberOnlySignIn: AccountService {
    /// Signs in to the account for `phoneNumber`, creating it the first time.
    /// - Returns: That number's family, or nil if it hasn't joined or created one yet.
    /// - Parameter currentHouseholdID: When set, the number is added to the account already on this phone instead.
    func signIn(phoneNumber: String, currentHouseholdID: String?) async throws -> RestoredSession?
}
