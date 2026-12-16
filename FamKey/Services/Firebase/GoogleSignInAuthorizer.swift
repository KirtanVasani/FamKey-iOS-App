import FirebaseCore
import GoogleSignIn
import UIKit

/// Google's sign-in screen, using the client ID from GoogleService-Info.plist.
/// That ID only appears there after Google is switched on in Firebase → Authentication → Sign-in method.
struct GoogleSignInAuthorizer: GoogleAuthorizing {
    let app: FirebaseApp

    @MainActor func authorize() async throws -> GoogleTokens? {
        guard let clientID = app.options.clientID else {
            throw FamKeyError.firebaseSetupIncomplete("Google sign-in isn't switched on (no client ID in GoogleService-Info.plist)")
        }
        guard let presenter = Self.topViewController() else { throw FamKeyError.signInFailed }
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        do {
            let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: presenter)
            guard let idToken = result.user.idToken?.tokenString else { throw FamKeyError.signInFailed }
            return GoogleTokens(idToken: idToken, accessToken: result.user.accessToken.tokenString)
        } catch let error as NSError where error.domain == kGIDSignInErrorDomain
            && error.code == GIDSignInError.canceled.rawValue {
            return nil
        }
    }

    /// Google's screen needs something to present from: the frontmost screen, including open sheets.
    @MainActor private static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive } ?? UIApplication.shared.connectedScenes.first as? UIWindowScene
        var top = scene?.windows.first { $0.isKeyWindow }?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }

    static func handle(_ url: URL) -> Bool {
        GIDSignIn.sharedInstance.handle(url)
    }
}
