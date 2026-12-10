import Foundation

/// Used when Firebase isn't set up: data never leaves the phone, so there is no account to sign in to.
struct LocalAccountService: AccountService {
    var backend: InMemoryBackend?

    func isSignedInWithApple() async -> Bool { false }

    func signInWithApple(_ credential: AppleCredential, currentHouseholdID: String?) async throws -> RestoredSession? {
        throw FamKeyError.appleSignInUnavailable
    }

    func deleteAccount(member: Member, apple: AppleCredential?) async throws {
        try await backend?.deleteAccountData(member: member)
    }
}
