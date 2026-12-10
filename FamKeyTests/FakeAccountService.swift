import Foundation
@testable import FamKey

/// Records Sign in with Apple calls and returns whatever the test sets up.
actor FakeAccountService: AccountService {
    var signedIn: Bool
    var result: Result<RestoredSession?, Error>
    private(set) var householdIDs: [String?] = []
    private(set) var deletedMemberIDs: [String] = []

    init(signedIn: Bool = false, result: Result<RestoredSession?, Error> = .success(nil)) {
        self.signedIn = signedIn
        self.result = result
    }

    func isSignedInWithApple() async -> Bool { signedIn }

    func signInWithApple(_ credential: AppleCredential, currentHouseholdID: String?) async throws -> RestoredSession? {
        householdIDs.append(currentHouseholdID)
        let restored = try result.get()
        signedIn = true
        return restored
    }

    func deleteAccount(member: Member, apple: AppleCredential?) async throws {
        deletedMemberIDs.append(member.id)
    }
}

extension AppleCredential {
    static func test(givenName: String? = nil) -> AppleCredential {
        var name = PersonNameComponents()
        name.givenName = givenName
        return AppleCredential(idToken: "token", rawNonce: "nonce", fullName: givenName == nil ? nil : name)
    }
}
