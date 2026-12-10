import SwiftUI

@main
struct FamKeyApp: App {
    @State private var session = SessionStore()
    private let services = FirebaseSetup.makeServices()

    var body: some Scene {
        WindowGroup {
            RootView(services: services, session: session)
        }
    }
}
