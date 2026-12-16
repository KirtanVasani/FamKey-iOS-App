import Foundation
import Observation

/// Two steps: type a phone number and get an SMS, then type (or autofill) the code.
/// What happens after the code is checked is up to the screen that opened it: signing in,
/// adding the number to an account, or confirming account deletion.
@Observable
@MainActor
final class PhoneSignInViewModel: Identifiable {
    enum Step: Equatable {
        case enterNumber
        case enterCode
    }

    let id = UUID()
    private(set) var step: Step = .enterNumber
    var countryCode = PhoneNumber.defaultCountryCode {
        didSet {
            let cleaned = PhoneNumber.cleanCountryCode(countryCode)
            if cleaned != countryCode { countryCode = cleaned }
            let number = PhoneNumber.cleanNumber(self.number, countryCode: countryCode)
            if number != self.number { self.number = number }
        }
    }
    /// Digits only, never longer than the country allows (10 for India).
    var number = "" {
        didSet {
            let cleaned = PhoneNumber.cleanNumber(number, countryCode: countryCode)
            if cleaned != number { number = cleaned }
        }
    }
    var code = "" {
        didSet {
            let cleaned = PhoneNumber.cleanCode(code, length: codeLength)
            if cleaned != code { code = cleaned }
        }
    }
    private(set) var isWorking = false
    private(set) var errorMessage: String?
    /// True once the code was accepted and the follow-up finished. The sheet closes itself then.
    private(set) var isFinished = false
    /// Set when the number is already known (confirming deletion), so it can't be changed.
    let fixedNumber: String?
    /// 6 for real SMS codes, 4 while the 0000 bypass is on.
    let codeLength: Int

    private var verificationID: String?
    private var sentTo: String?
    private let accounts: any AccountService
    private let onVerified: @MainActor (PhoneVerification) async throws -> Void

    init(
        accounts: any AccountService,
        fixedNumber: String? = nil,
        onVerified: @escaping @MainActor (PhoneVerification) async throws -> Void
    ) {
        self.accounts = accounts
        self.fixedNumber = fixedNumber
        self.codeLength = accounts.codeLength
        self.onVerified = onVerified
    }

    private var phoneNumber: String? {
        fixedNumber ?? PhoneNumber.international(countryCode: countryCode, number: number)
    }

    var canSendCode: Bool { phoneNumber != nil && !isWorking }

    /// Shown under the number field: what's wrong, or how many digits are still missing.
    var numberHint: (text: String, isProblem: Bool)? {
        guard fixedNumber == nil else { return nil }
        if let problem = PhoneNumber.problem(countryCode: countryCode, number: number) {
            return (problem, true)
        }
        if let progress = PhoneNumber.progress(countryCode: countryCode, number: number) {
            return (progress, false)
        }
        return nil
    }
    var canVerify: Bool { code.count == codeLength && !isWorking }

    /// "Sent to number ending 3210".
    var sentToText: String {
        "Sent to " + (sentTo.map(PhoneNumber.masked) ?? "your phone")
    }

    func sendCode() async {
        guard let phoneNumber, !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        errorMessage = nil
        do {
            verificationID = try await accounts.sendCode(to: phoneNumber)
            sentTo = phoneNumber
            code = ""
            step = .enterCode
        } catch {
            show(error)
        }
    }

    func verify() async {
        guard canVerify, let verificationID else { return }
        isWorking = true
        defer { isWorking = false }
        errorMessage = nil
        do {
            try await onVerified(PhoneVerification(verificationID: verificationID, code: code, phoneNumber: sentTo))
            isFinished = true
        } catch {
            show(error)
        }
    }

    func changeNumber() {
        guard fixedNumber == nil else { return }
        step = .enterNumber
        code = ""
        errorMessage = nil
    }

    private func show(_ error: Error) {
        errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }
}
