import Foundation

/// Checks for email sign-in, before anything is sent to Firebase.
enum EmailAddress {
    /// Firebase refuses passwords shorter than this.
    static let minimumPasswordLength = 6

    /// Trims spaces and lowercases, so "  Kirtan@Gmail.com " and "kirtan@gmail.com" are the same account.
    static func cleaned(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// Something@something.something, with no spaces. Firebase does the full check.
    static func isValid(_ text: String) -> Bool {
        let email = cleaned(text)
        let parts = email.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, !email.contains(" ") else { return false }
        let domain = parts[1]
        guard let dot = domain.lastIndex(of: "."), dot != domain.startIndex else { return false }
        return domain[domain.index(after: dot)...].count >= 2
    }

    /// What's wrong with the email, once something has been typed.
    static func problem(with text: String) -> String? {
        let email = cleaned(text)
        guard !email.isEmpty else { return nil }
        return isValid(email) ? nil : "Enter an email like name@gmail.com."
    }

    /// What's wrong with a new password, once something has been typed.
    static func passwordProblem(_ password: String) -> String? {
        guard !password.isEmpty, password.count < minimumPasswordLength else { return nil }
        return "Use at least \(minimumPasswordLength) characters."
    }
}
