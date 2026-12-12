import FirebaseAuth
import FirebaseFirestore
import Foundation
import Testing
@testable import FamKey

/// Unfinished Firebase setup shows what's missing instead of "An internal error has occurred".
struct FirebaseErrorMappingTests {
    private func authError(_ code: AuthErrorCode, response: String) -> NSError {
        NSError(domain: AuthErrorDomain, code: code.rawValue, userInfo: [
            "FIRAuthErrorUserInfoDeserializedResponseKey": ["message": response],
        ])
    }

    @Test func authNotStartedInConsole() {
        let error = FirestoreBackend.friendly(authError(.internalError, response: "CONFIGURATION_NOT_FOUND"))
        guard case FamKeyError.firebaseSetupIncomplete(let what) = error else {
            Issue.record("Got \(error)")
            return
        }
        #expect(what.contains("Authentication"))
    }

    @Test func smsWithoutBilling() {
        let error = FirestoreBackend.friendly(authError(.internalError, response: "BILLING_NOT_ENABLED"))
        #expect(error as? FamKeyError == .smsNotEnabled)
    }

    @Test func signInMethodSwitchedOff() {
        let error = FirestoreBackend.friendly(NSError(domain: AuthErrorDomain, code: AuthErrorCode.operationNotAllowed.rawValue))
        guard case FamKeyError.firebaseSetupIncomplete = error else {
            Issue.record("Got \(error)")
            return
        }
    }

    @Test func firestoreDatabaseMissing() {
        let missing = NSError(domain: FirestoreErrorDomain, code: FirestoreErrorCode.Code.notFound.rawValue, userInfo: [
            NSLocalizedDescriptionKey: "The database (default) does not exist for project famkey-ios-app",
        ])
        guard case FamKeyError.firebaseSetupIncomplete = FirestoreBackend.friendly(missing) else {
            Issue.record("Missing database should say setup is incomplete")
            return
        }
        // A deleted car or key is still "no longer exists".
        let gone = NSError(domain: FirestoreErrorDomain, code: FirestoreErrorCode.Code.notFound.rawValue)
        #expect(FirestoreBackend.friendly(gone) as? FamKeyError == .notFound)
    }

    @Test func rulesDenialIsStillNoAccess() {
        let denied = NSError(domain: FirestoreErrorDomain, code: FirestoreErrorCode.Code.permissionDenied.rawValue, userInfo: [
            NSLocalizedDescriptionKey: "Missing or insufficient permissions.",
        ])
        #expect(FirestoreBackend.friendly(denied) as? FamKeyError == .noAccess)
    }
}
