import Foundation

/// What Google hands back after the person picks their Google account. Firebase turns it into a sign-in.
struct GoogleTokens: Sendable, Equatable {
    let idToken: String
    let accessToken: String
}

/// Shows Google's own "Choose an account" screen. A protocol so previews and tests can fake it.
protocol GoogleAuthorizing: Sendable {
    /// - Returns: The tokens, or nil if the person closed Google's screen without choosing.
    @MainActor func authorize() async throws -> GoogleTokens?
}

/// For on-device mode, where there is no online account to sign in to.
struct UnavailableGoogleAuthorizer: GoogleAuthorizing {
    @MainActor func authorize() async throws -> GoogleTokens? {
        throw FamKeyError.signInUnavailable
    }
}
