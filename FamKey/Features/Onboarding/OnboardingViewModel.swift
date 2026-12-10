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

    /// Online families start by signing in with a phone number; on-device mode goes straight to the details.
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

    /// Skipping sign-in is only for testing against the emulator. Family phones always sign in,
    /// so a reinstall or new iPhone can find the family again.
    var canSkipSignIn: Bool { services.mode == .emulator }

    /// Someone who left a family is still signed in, so they skip straight to the details.
    func checkExistingAccount() async {
        guard step == .signIn, await services.accounts.signedInPhoneNumber() != nil else { return }
        step = .details
    }

    /// The phone number and code sheet. Once the code is accepted, the person goes back into their
    /// family if the number already has one, or on to joining or creating a family.
    func makePhoneSignIn() -> PhoneSignInViewModel {
        PhoneSignInViewModel(accounts: services.accounts) { [weak self] verification in
            try await self?.signIn(with: verification)
        }
    }

    func signIn(with verification: PhoneVerification) async throws {
        if let restored = try await services.accounts.signIn(with: verification, currentHouseholdID: nil) {
            session.signIn(household: restored.household, member: restored.member)
            return
        }
        step = .details
    }

    func skipSignIn() {
        guard canSkipSignIn else { return }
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
