import UIKit

/// SwiftUI apps have no app delegate by default. Firebase phone sign-in needs one that hands it
/// notifications: before sending an SMS it checks that a test notification reaches it, and refuses otherwise.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any]
    ) async -> UIBackgroundFetchResult {
        FirebaseSetup.handleNotification(userInfo)
        return .noData
    }
}
