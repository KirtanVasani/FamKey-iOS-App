import Foundation
@testable import FamKey

/// Records phone sign-in calls and returns whatever the test sets up.
actor FakeAccountService: AccountService {
    var phoneNumber: String?
    var result: Result<RestoredSession?, Error>
    var sendFailure: Error?
    private(set) var sentTo: [String] = []
    private(set) var verifications: [PhoneVerification] = []
    private(set) var householdIDs: [String?] = []
    private(set) var deletions: [(memberID: String, verification: PhoneVerification?)] = []
    private(set) var signOutCount = 0
    var currentSession: RestoredSession?

    init(phoneNumber: String? = nil, result: Result<RestoredSession?, Error> = .success(nil), sendFailure: Error? = nil) {
        self.phoneNumber = phoneNumber
        self.result = result
        self.sendFailure = sendFailure
    }

    var deletedMemberIDs: [String] { deletions.map(\.memberID) }

    func signedInPhoneNumber() async -> String? { phoneNumber }

    func sendCode(to phoneNumber: String) async throws -> String {
        if let sendFailure { throw sendFailure }
        sentTo.append(phoneNumber)
        return "verification-\(sentTo.count)"
    }

    func signIn(with verification: PhoneVerification, currentHouseholdID: String?) async throws -> RestoredSession? {
        verifications.append(verification)
        householdIDs.append(currentHouseholdID)
        let restored = try result.get()
        phoneNumber = sentTo.last ?? "+910000000000"
        return restored
    }

    func deleteAccount(member: Member, verification: PhoneVerification?) async throws {
        deletions.append((member.id, verification))
    }

    func signOut() async throws {
        signOutCount += 1
        phoneNumber = nil
    }

    func setCurrentSession(_ session: RestoredSession?) { currentSession = session }

    func sessionForCurrentAccount() async throws -> RestoredSession? { currentSession }
}
