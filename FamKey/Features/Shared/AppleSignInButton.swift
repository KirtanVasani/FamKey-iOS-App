import AuthenticationServices
import SwiftUI

/// Apple's Sign in with Apple button, wired up with a fresh nonce for each attempt.
/// Hands back an `AppleCredential`, or an error. Cancelling does nothing.
struct AppleSignInButton: View {
    var label: SignInWithAppleButton.Label = .signIn
    let onCredential: (AppleCredential) -> Void
    let onError: (Error) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var rawNonce = ""

    var body: some View {
        SignInWithAppleButton(label) { request in
            rawNonce = AppleNonce.make()
            request.requestedScopes = [.fullName]
            request.nonce = AppleNonce.sha256(rawNonce)
        } onCompletion: { result in
            switch result {
            case .success(let authorization):
                guard let apple = authorization.credential as? ASAuthorizationAppleIDCredential,
                      let tokenData = apple.identityToken,
                      let token = String(data: tokenData, encoding: .utf8)
                else {
                    onError(FamKeyError.appleSignInFailed)
                    return
                }
                onCredential(AppleCredential(
                    idToken: token,
                    rawNonce: rawNonce,
                    fullName: apple.fullName,
                    authorizationCode: apple.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }
                ))
            case .failure(let error):
                if (error as? ASAuthorizationError)?.code == .canceled { return }
                onError(error)
            }
        }
        .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
        // Apple's button keeps its first style, so rebuild it when light/dark mode changes.
        .id(colorScheme)
        .frame(height: 50)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

#if DEBUG
#Preview {
    AppleSignInButton(onCredential: { _ in }, onError: { _ in })
        .padding()
}
#endif
