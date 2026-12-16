import Foundation

/// The set of repositories the app talks to. Views and ViewModels only see these protocols,
/// so the backend can change without touching any screen.
struct AppServices: Sendable {
    let households: any HouseholdRepository
    let cars: any CarRepository
    let keys: any KeyRepository
    let trips: any TripRepository
    let reservations: any ReservationRepository
    var accounts: any AccountService = LocalAccountService()
    var mode: BackendMode = .local
    var connection: any ConnectionMonitor = AlwaysOnlineMonitor()
    /// Google's "Choose an account" screen.
    var google: any GoogleAuthorizing = UnavailableGoogleAuthorizer()

    static func local(_ backend: InMemoryBackend) -> AppServices {
        AppServices(households: backend, cars: backend, keys: backend, trips: backend, reservations: backend,
                    accounts: LocalAccountService(backend: backend), mode: .local)
    }

    static func firestore(_ backend: FirestoreBackend, mode: BackendMode) -> AppServices {
        AppServices(households: backend, cars: backend, keys: backend, trips: backend, reservations: backend, accounts: backend, mode: mode,
                    connection: NetworkConnectionMonitor())
    }
}
