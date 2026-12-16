import Foundation
import UIKit
import Observation

@Observable
@MainActor
final class HouseholdViewModel {
    private(set) var members: [Member] = []
    private(set) var isLoading = true
    private(set) var loadError: String?
    private(set) var member: Member
    var displayName: String
    var alert: AlertMessage?
    /// nil until checked.
    private(set) var isSignedIn: Bool?
    /// The number this account is tied to, when signed in.
    private(set) var phoneNumber: String?
    /// How this account signs in (Google, or a phone number), when signed in.
    private(set) var account: SignedInAccount?
    private(set) var isConnectingGoogle = false

    var isGoogleAccount: Bool { account?.isGoogle == true }
    var isEmailAccount: Bool { if case .email = account { true } else { false } }
    /// Accounts with neither Google nor an email can add one, so the family can be found again.
    var canAddSignIn: Bool { isSignedIn != nil && !isGoogleAccount && !isEmailAccount }

    /// The sheet for adding an email and password to this account, keeping this family.
    func makeEmailLink() -> EmailSignInViewModel {
        EmailSignInViewModel(accounts: services.accounts, allowsSignIn: false) { [weak self] _, email, password in
            guard let self else { return }
            _ = try await services.accounts.createAccount(email: email, password: password, currentHouseholdID: household.id)
            await loadAccount()
        }
    }

    /// Email accounts confirm the deletion with their password.
    func deleteEmailAccount(password: String) async {
        isDeletingAccount = true
        defer { isDeletingAccount = false }
        do {
            try await services.accounts.reauthenticate(password: password)
            try await deleteAccount(verification: nil)
        } catch {
            alert = AlertMessage(title: "Couldn't delete your account", error: error)
        }
    }
    private(set) var isDeletingAccount = false

    let household: Household
    private let services: AppServices
    private let session: SessionStore

    init(household: Household, member: Member, services: AppServices, session: SessionStore) {
        self.household = household
        self.member = member
        self.displayName = member.displayName
        self.services = services
        self.session = session
    }

    var isAdmin: Bool { member.isAdmin }

    var inviteMessage: String {
        "Join \(household.name) on FamKey to see which vehicle is free and where its key is. Invite code: \(household.inviteCode)"
    }

    var canSaveName: Bool {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && trimmed != member.displayName
    }

    func observe() async {
        loadError = nil
        do {
            for try await value in services.households.members(in: household.id) {
                members = value
                isLoading = false
                // Pick up role changes, for example being promoted to admin.
                if let me = value.first(where: { $0.id == member.id }), me != member {
                    member = me
                    session.update(member: me)
                }
            }
        } catch {
            isLoading = false
            loadError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    /// Only online families have accounts to sign in to.
    var showsAccountSection: Bool { services.mode.isShared }

    func loadAccount() async {
        guard showsAccountSection else { return }
        phoneNumber = await services.accounts.signedInPhoneNumber()
        account = await services.accounts.signedInAccount()
        isSignedIn = account != nil
    }

    /// Adds a Google account to this account, keeping this family. Afterwards, signing in with
    /// that Google account on any iPhone comes back here.
    func connectGoogle() async {
        guard !isConnectingGoogle else { return }
        isConnectingGoogle = true
        defer { isConnectingGoogle = false }
        do {
            guard let tokens = try await services.google.authorize() else { return }
            _ = try await services.accounts.signIn(withGoogle: tokens, currentHouseholdID: household.id)
            await loadAccount()
        } catch {
            alert = AlertMessage(title: "Couldn't connect Google", error: error)
        }
    }

    /// Adds a phone number to an account that joined without one, keeping this family.
    func makePhoneLink() -> PhoneSignInViewModel {
        PhoneSignInViewModel(accounts: services.accounts) { [weak self] verification in
            guard let self else { return }
            _ = try await services.accounts.signIn(with: verification, currentHouseholdID: household.id)
            await loadAccount()
        }
    }

    private(set) var isSavingPhoto = false

    /// Shrinks the photo and saves it on this person, so the whole family sees it. Nil removes it.
    func setPhoto(_ image: UIImage?) async {
        var updated = member
        if let image {
            guard let data = AvatarImage.prepared(from: image) else {
                alert = AlertMessage(title: "Couldn't use that photo", message: "Try a different photo.")
                return
            }
            updated.photo = data
        } else {
            updated.photo = nil
        }
        isSavingPhoto = true
        defer { isSavingPhoto = false }
        do {
            try await services.households.updateMember(updated)
            member = updated
            session.update(member: updated)
        } catch {
            alert = AlertMessage(title: "Couldn't save your photo", error: error)
        }
    }

    func saveName() async {
        guard canSaveName else { return }
        var updated = member
        updated.displayName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try await services.households.updateMember(updated)
            member = updated
            session.update(member: updated)
        } catch {
            alert = AlertMessage(title: "Couldn't save your name", error: error)
        }
    }

    /// Accounts tied to a phone number confirm the deletion with a fresh SMS code.
    var deletionNeedsCode: Bool { !isGoogleAccount && !isEmailAccount && isSignedIn == true && phoneNumber != nil }

    /// Google accounts confirm the deletion by picking the Google account again.
    func deleteGoogleAccount() async {
        isDeletingAccount = true
        defer { isDeletingAccount = false }
        do {
            guard let tokens = try await services.google.authorize() else { return }
            try await services.accounts.reauthenticate(withGoogle: tokens)
            try await deleteAccount(verification: nil)
        } catch {
            alert = AlertMessage(title: "Couldn't delete your account", error: error)
        }
    }

    /// The code sheet for confirming deletion. Errors (like still holding a key) show in the sheet.
    func makeDeletionConfirmation() -> PhoneSignInViewModel? {
        guard let phoneNumber else { return nil }
        return PhoneSignInViewModel(accounts: services.accounts, fixedNumber: phoneNumber) { [weak self] verification in
            try await self?.deleteAccount(verification: verification)
        }
    }

    /// For accounts without a phone number (on-device, or emulator testing). Errors show as an alert.
    func deleteAccount() async {
        isDeletingAccount = true
        defer { isDeletingAccount = false }
        do {
            try await deleteAccount(verification: nil)
        } catch {
            alert = AlertMessage(title: "Couldn't delete your account", error: error)
        }
    }

    private func deleteAccount(verification: PhoneVerification?) async throws {
        try await services.accounts.deleteAccount(member: member, verification: verification)
        session.signOut()
    }

    /// Signed-in accounts get back in with their phone number; others need the invite code.
    var logOutMessage: String {
        if case .google(let email) = account {
            return "Sign in again with Google (\(email)) to come back to \(household.name)."
        }
        if case .email(let email) = account {
            return "Sign in again with \(email) and your password to come back to \(household.name)."
        }
        if isSignedIn == true, services.google is UnavailableGoogleAuthorizer {
            return "Sign in again with your phone number to come back to \(household.name)."
        }
        return "You'll need the invite code \(household.inviteCode) to come back to \(household.name). Add Google or an email first to sign back in with it instead."
    }

    func logOut() async {
        do {
            try await services.accounts.signOut()
            session.signOut()
        } catch {
            alert = AlertMessage(title: "Couldn't log out", error: error)
        }
    }

    func leave() async {
        do {
            try await services.households.leaveHousehold(member: member)
            session.signOut()
        } catch {
            alert = AlertMessage(title: "Couldn't leave the family", error: error)
        }
    }
}
