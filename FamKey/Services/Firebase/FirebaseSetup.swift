import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import Foundation

/// Picks the backend at launch:
/// 1. `-useFirebaseEmulator` launch argument → Firebase Local Emulator on this Mac (development).
/// 2. `GoogleService-Info.plist` in the app → your real Firebase project.
/// 3. Otherwise → on-device only, so the app still runs before Firebase is set up.
enum FirebaseSetup {
    /// TEMPORARY: sign in with the code 0000 instead of a real SMS. See `BypassOTPAccountService`.
    static let usesOTPBypass = true

    static func makeServices(arguments: [String] = ProcessInfo.processInfo.arguments) -> AppServices {
        if arguments.contains("-useLocalBackend") {
            return .local(InMemoryBackend.persistent())
        }
        if arguments.contains("-useFirebaseEmulator"), let app = configureEmulator() {
            return .firestore(FirestoreBackend(app: app), mode: .emulator)
        }
        if Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil {
            FirebaseApp.configure()
            if let app = FirebaseApp.app() {
                let backend = FirestoreBackend(app: app)
                var services = AppServices.firestore(backend, mode: .firebase)
                services.google = GoogleSignInAuthorizer(app: app)
                if usesOTPBypass {
                    services.accounts = BypassOTPAccountService(wrapping: backend)
                }
                return services
            }
        }
        return .local(InMemoryBackend.persistent())
    }

    /// Passes links meant for Firebase Auth (phone sign-in's web check) back to it.
    static func handleOpenURL(_ url: URL) {
        if GoogleSignInAuthorizer.handle(url) { return }
        for app in FirebaseApp.allApps?.values.map({ $0 }) ?? [] where Auth.auth(app: app).canHandle(url) {
            return
        }
    }

    /// Passes notifications meant for Firebase Auth to it. Every configured app is asked, because
    /// the emulator tests run several apps (one per pretend person) in the same process.
    static func handleNotification(_ userInfo: [AnyHashable: Any]) {
        for app in FirebaseApp.allApps?.values.map({ $0 }) ?? [] where Auth.auth(app: app).canHandleNotification(userInfo) {
            return
        }
    }

    /// Configures a Firebase app that talks to the Local Emulator Suite.
    /// Project IDs starting with "demo-" never reach real Firebase servers, so these placeholder values are safe.
    static func configureEmulator(name: String? = nil, host: String = "127.0.0.1") -> FirebaseApp? {
        let options = FirebaseOptions(googleAppID: "1:000000000000:ios:0000000000000000", gcmSenderID: "000000000000")
        options.projectID = "demo-famkey"
        options.apiKey = "demo-api-key-for-local-emulator"
        if let name {
            FirebaseApp.configure(name: name, options: options)
        } else {
            FirebaseApp.configure(options: options)
        }
        guard let app = name.flatMap({ FirebaseApp.app(name: $0) }) ?? FirebaseApp.app() else { return nil }

        Auth.auth(app: app).useEmulator(withHost: host, port: 9099)
        let firestore = Firestore.firestore(app: app)
        firestore.useEmulator(withHost: host, port: 8080)
        let settings = firestore.settings
        settings.isSSLEnabled = false
        settings.cacheSettings = MemoryCacheSettings()
        firestore.settings = settings
        return app
    }
}
