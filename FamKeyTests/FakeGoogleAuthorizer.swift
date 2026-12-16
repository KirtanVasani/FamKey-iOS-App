import Foundation
@testable import FamKey

/// Pretends the person picked a Google account. The "ID token" is just their email, which
/// `FakeAccountService` uses to find their family. Nil pretends they closed the picker.
struct FakeGoogleAuthorizer: GoogleAuthorizing {
    var email: String?

    @MainActor func authorize() async throws -> GoogleTokens? {
        email.map { GoogleTokens(idToken: $0, accessToken: "access") }
    }
}
