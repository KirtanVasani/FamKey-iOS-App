#if DEBUG
import Foundation

/// An account service for previews: "sends" a code instantly, or fails with the given error.
struct PreviewAccounts: AccountService {
    var phoneNumber: String?
    var failure: FamKeyError?

    func signedInPhoneNumber() async -> String? { phoneNumber }

    func sendCode(to phoneNumber: String) async throws -> String {
        if let failure { throw failure }
        return "preview-verification"
    }

    func signIn(with verification: PhoneVerification, currentHouseholdID: String?) async throws -> RestoredSession? {
        if let failure { throw failure }
        return nil
    }

    func deleteAccount(member: Member, verification: PhoneVerification?) async throws {
        if let failure { throw failure }
    }

    func signOut() async throws {
        if let failure { throw failure }
    }

    func sessionForCurrentAccount() async throws -> RestoredSession? { nil }
}
#endif
