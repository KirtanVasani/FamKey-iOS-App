import Foundation
@testable import FamKey

/// Records phone sign-in calls and returns whatever the test sets up.
actor FakeAccountService: NumberOnlySignIn {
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
        googleEmail = nil
        signedInEmail = nil
    }

    /// Number-only sign-in (SMS off): each number has its own family, or none.
    var familiesByNumber: [String: RestoredSession] = [:]
    private(set) var numberSignIns: [(number: String, householdID: String?)] = []

    func setFamily(_ session: RestoredSession, for number: String) { familiesByNumber[number] = session }

    func signIn(phoneNumber: String, currentHouseholdID: String?) async throws -> RestoredSession? {
        numberSignIns.append((phoneNumber, currentHouseholdID))
        self.phoneNumber = phoneNumber
        currentSession = familiesByNumber[phoneNumber]
        return currentHouseholdID == nil ? currentSession : nil
    }

    /// Google sign-in: each Google email has its own family, or none.
    var familiesByGoogleEmail: [String: RestoredSession] = [:]
    private(set) var googleEmail: String?
    private(set) var googleSignIns: [(tokens: GoogleTokens, householdID: String?)] = []
    private(set) var reauthentications: [GoogleTokens] = []

    func setFamily(_ session: RestoredSession, forGoogle email: String) { familiesByGoogleEmail[email] = session }

    /// Email sign-in: email → (password, family).
    var emailAccounts: [String: (password: String, family: RestoredSession?)] = [:]
    private(set) var signedInEmail: String?
    private(set) var passwordResets: [String] = []
    private(set) var passwordChecks: [String] = []

    func addEmailAccount(_ email: String, password: String, family: RestoredSession?) {
        emailAccounts[email] = (password, family)
    }

    func signIn(email: String, password: String) async throws -> RestoredSession? {
        guard let account = emailAccounts[email], account.password == password else { throw FamKeyError.wrongEmailOrPassword }
        signedInEmail = email
        currentSession = account.family
        return account.family
    }

    func createAccount(email: String, password: String, currentHouseholdID: String?) async throws -> RestoredSession? {
        guard emailAccounts[email] == nil else { throw FamKeyError.emailInUse }
        emailAccounts[email] = (password, currentHouseholdID == nil ? nil : currentSession)
        signedInEmail = email
        return nil
    }

    func sendPasswordReset(to email: String) async throws { passwordResets.append(email) }

    func reauthenticate(password: String) async throws {
        passwordChecks.append(password)
        guard let signedInEmail, emailAccounts[signedInEmail]?.password == password else { throw FamKeyError.wrongEmailOrPassword }
    }

    func signedInAccount() async -> SignedInAccount? {
        if let googleEmail { return .google(email: googleEmail) }
        if let signedInEmail { return .email(signedInEmail) }
        return phoneNumber.map(SignedInAccount.phone)
    }

    func signIn(withGoogle tokens: GoogleTokens, currentHouseholdID: String?) async throws -> RestoredSession? {
        googleSignIns.append((tokens, currentHouseholdID))
        googleEmail = tokens.idToken
        if currentHouseholdID != nil { return nil }
        currentSession = familiesByGoogleEmail[tokens.idToken]
        return currentSession
    }

    func reauthenticate(withGoogle tokens: GoogleTokens) async throws {
        reauthentications.append(tokens)
    }

    func setCurrentSession(_ session: RestoredSession?) { currentSession = session }

    func sessionForCurrentAccount() async throws -> RestoredSession? { currentSession }
}
