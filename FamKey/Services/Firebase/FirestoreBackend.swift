import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import Foundation
import OSLog

private let logger = Logger(subsystem: "com.kirtanvasani.FamKey", category: "Firebase")

/// The shared backend: Firebase Auth for identity and Firestore for data.
/// Each repository protocol is implemented in its own extension file.
final class FirestoreBackend: @unchecked Sendable {
    let db: Firestore
    let auth: Auth

    init(app: FirebaseApp) {
        db = Firestore.firestore(app: app)
        auth = Auth.auth(app: app)
    }

    // MARK: Identity

    /// Signs in anonymously the first time. Firebase keeps this account in the Keychain, so the same
    /// person gets the same ID on every launch. A phone number is linked to this account at sign-in.
    func currentUserID() async throws -> String {
        if let user = auth.currentUser { return user.uid }
        do {
            return try await auth.signInAnonymously().user.uid
        } catch {
            throw Self.friendly(error)
        }
    }

    // MARK: Paths

    func household(_ id: String) -> DocumentReference { db.collection("households").document(id) }
    func members(_ householdID: String) -> CollectionReference { household(householdID).collection("members") }
    func cars(_ householdID: String) -> CollectionReference { household(householdID).collection("cars") }
    func keys(_ householdID: String) -> CollectionReference { household(householdID).collection("keys") }
    func trips(_ householdID: String) -> CollectionReference { household(householdID).collection("trips") }
    func reservations(_ householdID: String) -> CollectionReference { household(householdID).collection("reservations") }
    func inviteCode(_ code: String) -> DocumentReference { db.collection("inviteCodes").document(code) }

    // MARK: Listening

    /// Turns a Firestore snapshot listener into an async stream. The listener is removed when the
    /// stream ends (for example when the screen goes away).
    func listen<T: Sendable>(
        _ makeQuery: @escaping @Sendable () -> Query,
        map: @escaping @Sendable ([QueryDocumentSnapshot]) -> T
    ) -> AsyncThrowingStream<T, Error> {
        AsyncThrowingStream { continuation in
            let holder = ListenerHolder()
            let task = Task {
                do {
                    _ = try await self.currentUserID()
                } catch {
                    continuation.finish(throwing: error)
                    return
                }
                let registration = makeQuery().addSnapshotListener { snapshot, error in
                    if let error {
                        continuation.finish(throwing: Self.friendly(error))
                        return
                    }
                    if let snapshot {
                        continuation.yield(map(snapshot.documents))
                    }
                }
                holder.set(registration)
            }
            continuation.onTermination = { _ in
                task.cancel()
                holder.remove()
            }
        }
    }

    // MARK: Transactions

    /// Runs `body` as a Firestore transaction: all its reads and writes happen as one step, and Firestore
    /// retries it if another phone changed the same documents in the meantime.
    /// Errors thrown inside (such as `FamKeyError.carAlreadyInUse`) come out unchanged.
    func transaction<T>(_ body: @escaping (Transaction) throws -> T) async throws -> T {
        let thrown = ErrorBox()
        do {
            let result = try await db.runTransaction { transaction, errorPointer -> Any? in
                do {
                    thrown.error = nil
                    return try body(transaction)
                } catch {
                    thrown.error = error
                    errorPointer?.pointee = error as NSError
                    return nil
                }
            }
            guard let value = result as? T else { throw thrown.error ?? FamKeyError.notFound }
            return value
        } catch {
            throw thrown.error ?? Self.friendly(error)
        }
    }

    // MARK: Errors

    /// Maps Firebase errors to messages family members understand. The full error goes to the
    /// Xcode console (and Console.app) under the "Firebase" category, so nothing is lost.
    static func friendly(_ error: Error) -> Error {
        if error is FamKeyError { return error }
        let nsError = error as NSError
        logger.error("Firebase error \(nsError.domain, privacy: .public) \(nsError.code, privacy: .public): \(String(describing: nsError), privacy: .public)")
        // Server reasons like CONFIGURATION_NOT_FOUND are buried in the error's details.
        let details = String(describing: nsError) + String(describing: nsError.userInfo)

        if nsError.domain == FirestoreErrorDomain, let code = FirestoreErrorCode.Code(rawValue: nsError.code) {
            switch code {
            case .unavailable, .deadlineExceeded: return FamKeyError.offline
            case .notFound where details.contains("database"):
                return FamKeyError.firebaseSetupIncomplete("the Firestore database hasn't been created")
            case .permissionDenied where details.contains("API has not been used") || details.contains("on the service"):
                return FamKeyError.firebaseSetupIncomplete("Cloud Firestore isn't switched on")
            case .permissionDenied, .unauthenticated: return FamKeyError.noAccess
            case .notFound: return FamKeyError.notFound
            default: return error
            }
        }
        if nsError.domain == AuthErrorDomain, let code = AuthErrorCode(rawValue: nsError.code) {
            if details.contains("CONFIGURATION_NOT_FOUND") {
                return FamKeyError.firebaseSetupIncomplete("Authentication hasn't been started in the Firebase console")
            }
            if details.contains("BILLING_NOT_ENABLED") { return FamKeyError.smsNotEnabled }
            switch code {
            case .networkError: return FamKeyError.offline
            case .invalidPhoneNumber, .missingPhoneNumber: return FamKeyError.invalidPhoneNumber
            case .invalidVerificationCode, .missingVerificationCode: return FamKeyError.wrongCode
            case .sessionExpired: return FamKeyError.codeExpired
            case .tooManyRequests, .quotaExceeded: return FamKeyError.tooManyAttempts
            case .credentialAlreadyInUse: return FamKeyError.phoneNumberInUse
            // A sign-in method that is switched off in the Firebase console.
            case .operationNotAllowed, .adminRestrictedOperation:
                return FamKeyError.firebaseSetupIncomplete("a sign-in method (Anonymous, Phone or Email/Password) is switched off")
            default: return error
            }
        }
        return error
    }
}

/// Holds a listener registration that is created after an async sign-in check.
final class ListenerHolder: @unchecked Sendable {
    private let lock = NSLock()
    private var registration: ListenerRegistration?
    private var isRemoved = false

    func set(_ registration: ListenerRegistration) {
        lock.lock(); defer { lock.unlock() }
        if isRemoved { registration.remove() } else { self.registration = registration }
    }

    func remove() {
        lock.lock(); defer { lock.unlock() }
        isRemoved = true
        registration?.remove()
        registration = nil
    }
}

private final class ErrorBox: @unchecked Sendable {
    var error: Error?
}
