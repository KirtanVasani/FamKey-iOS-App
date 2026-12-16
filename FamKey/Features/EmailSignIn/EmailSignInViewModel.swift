import Foundation
import Observation

/// Email and password: sign in, create an account, or get a reset link.
@Observable
@MainActor
final class EmailSignInViewModel: Identifiable {
    enum Mode: String, CaseIterable, Identifiable {
        case signIn
        case create

        var id: String { rawValue }
        var title: String { self == .signIn ? "Sign In" : "Create Account" }
    }

    let id = UUID()
    var mode: Mode {
        didSet { errorMessage = nil; infoMessage = nil }
    }
    var email = "" {
        didSet { errorMessage = nil }
    }
    var password = "" {
        didSet { errorMessage = nil }
    }
    private(set) var isWorking = false
    private(set) var errorMessage: String?
    /// For example "Check your email" after asking for a reset link.
    private(set) var infoMessage: String?
    private(set) var isFinished = false

    /// False when adding an email to an account that already has a family: only "create" makes sense.
    let allowsSignIn: Bool

    private let accounts: any AccountService
    private let onSubmit: @MainActor (Mode, String, String) async throws -> Void

    init(
        accounts: any AccountService,
        mode: Mode = .signIn,
        allowsSignIn: Bool = true,
        onSubmit: @escaping @MainActor (Mode, String, String) async throws -> Void
    ) {
        self.accounts = accounts
        self.mode = allowsSignIn ? mode : .create
        self.allowsSignIn = allowsSignIn
        self.onSubmit = onSubmit
    }

    var title: String {
        if !allowsSignIn { return "Add email sign-in" }
        return mode == .signIn ? "Sign in with email" : "Create your account"
    }

    var message: String {
        if !allowsSignIn {
            return "Choose an email and password. You can then use them to get back into this family on any iPhone."
        }
        return mode == .signIn
            ? "Use the email and password you chose when you made your FamKey account."
            : "Your email keeps your place in the family if you reinstall FamKey or get a new iPhone. We never send you marketing."
    }

    var submitLabel: String { mode == .signIn ? "Sign in" : "Create account" }

    var emailProblem: String? { EmailAddress.problem(with: email) }

    /// Shown under the password while creating an account.
    var passwordHint: (text: String, isProblem: Bool)? {
        guard mode == .create else { return nil }
        if let problem = EmailAddress.passwordProblem(password) { return (problem, true) }
        return password.isEmpty ? ("At least \(EmailAddress.minimumPasswordLength) characters.", false) : nil
    }

    var canSubmit: Bool {
        EmailAddress.isValid(email) && password.count >= EmailAddress.minimumPasswordLength && !isWorking
    }

    func submit() async {
        guard canSubmit else { return }
        isWorking = true
        defer { isWorking = false }
        errorMessage = nil
        do {
            try await onSubmit(mode, EmailAddress.cleaned(email), password)
            isFinished = true
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    var canResetPassword: Bool { mode == .signIn && EmailAddress.isValid(email) && !isWorking }

    func resetPassword() async {
        guard EmailAddress.isValid(email) else {
            errorMessage = "Type your email first, then tap Forgot password."
            return
        }
        isWorking = true
        defer { isWorking = false }
        errorMessage = nil
        do {
            try await accounts.sendPasswordReset(to: EmailAddress.cleaned(email))
            // Same words whether or not the email has an account, so nobody can check who uses FamKey.
            infoMessage = "If \(EmailAddress.cleaned(email)) has a FamKey account, a link to choose a new password is on its way. Check spam too."
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }
}
