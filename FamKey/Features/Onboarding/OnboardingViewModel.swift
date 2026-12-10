import Foundation
import Observation

@Observable
@MainActor
final class OnboardingViewModel {
    enum Mode: String, CaseIterable, Identifiable {
        case join
        case create

        var id: String { rawValue }
        var title: String { self == .join ? "Join Family" : "Create Family" }
    }

    /// Online families start with Sign in with Apple; on-device mode goes straight to the details.
    enum Step: Equatable {
        case signIn
        case details
    }

    private(set) var step: Step
    var mode: Mode = .join
    var displayName = ""
    var householdName = ""
    var inviteCode = ""
    private(set) var isWorking = false
    var alert: AlertMessage?

    private let services: AppServices
    private let session: SessionStore

    init(services: AppServices, session: SessionStore) {
        self.services = services
        self.session = session
        step = services.mode.isShared ? .signIn : .details
    }

    /// Skipping Apple sign-in is only for testing against the emulator. Family phones always sign in,
    /// so a reinstall or new iPhone can find the family again.
    var canSkipAppleSignIn: Bool { services.mode == .emulator }

    /// Someone who left a family is still signed in with Apple, so they skip straight to the details.
    func checkExistingAccount() async {
        guard step == .signIn, await services.accounts.isSignedInWithApple() else { return }
        step = .details
    }

    func signInWithApple(_ credential: AppleCredential) async {
        isWorking = true
        defer { isWorking = false }
        do {
            if let restored = try await services.accounts.signInWithApple(credential, currentHouseholdID: nil) {
                // This Apple ID already belongs to a family: go straight back in.
                session.signIn(household: restored.household, member: restored.member)
                return
            }
            if trimmed(displayName).isEmpty, let givenName = credential.fullName?.givenName {
                displayName = givenName
            }
            step = .details
        } catch {
            appleSignInFailed(error)
        }
    }

    func appleSignInFailed(_ error: Error) {
        alert = AlertMessage(title: "Couldn't sign in", error: error)
    }

    func skipAppleSignIn() {
        guard canSkipAppleSignIn else { return }
        step = .details
    }

    /// The DEMO42 sample family only exists in the on-device backend.
    var showsDemoHint: Bool { !services.mode.isShared }

    var canContinue: Bool {
        guard !trimmed(displayName).isEmpty, !isWorking else { return false }
        switch mode {
        case .join: return InviteCode.normalize(inviteCode).count == InviteCode.length
        case .create: return !trimmed(householdName).isEmpty
        }
    }

    func submit() async {
        guard canContinue else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            let (household, member): (Household, Member)
            switch mode {
            case .join:
                (household, member) = try await services.households.joinHousehold(
                    inviteCode: inviteCode, displayName: trimmed(displayName)
                )
            case .create:
                (household, member) = try await services.households.createHousehold(
                    name: trimmed(householdName), adminName: trimmed(displayName)
                )
            }
            session.signIn(household: household, member: member)
        } catch {
            alert = AlertMessage(title: mode == .join ? "Couldn't join" : "Couldn't create family", error: error)
        }
    }

    private func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
