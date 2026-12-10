import Foundation

/// Used when Firebase isn't set up: data never leaves the phone, so there is no account to sign in to.
struct LocalAccountService: AccountService {
    var backend: InMemoryBackend?

    func signedInPhoneNumber() async -> String? { nil }

    func sendCode(to phoneNumber: String) async throws -> String {
        throw FamKeyError.signInUnavailable
    }

    func signIn(with verification: PhoneVerification, currentHouseholdID: String?) async throws -> RestoredSession? {
        throw FamKeyError.signInUnavailable
    }

    func deleteAccount(member: Member, verification: PhoneVerification?) async throws {
        try await backend?.deleteAccountData(member: member)
    }
}
