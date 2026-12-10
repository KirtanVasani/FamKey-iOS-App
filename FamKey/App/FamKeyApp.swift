import SwiftUI

@main
struct FamKeyApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var session = SessionStore()
    private let services = FirebaseSetup.makeServices()

    var body: some Scene {
        WindowGroup {
            RootView(services: services, session: session)
                // Phone sign-in's web check (reCAPTCHA) returns to the app through a link.
                .onOpenURL { FirebaseSetup.handleOpenURL($0) }
        }
    }
}
