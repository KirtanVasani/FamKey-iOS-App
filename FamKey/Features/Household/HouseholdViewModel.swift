import Foundation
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
    private(set) var isSignedInWithApple: Bool?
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
        "Join \(household.name) on FamKey to see which car is free and where its key is. Invite code: \(household.inviteCode)"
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
        isSignedInWithApple = await services.accounts.isSignedInWithApple()
    }

    func signInWithApple(_ credential: AppleCredential) async {
        do {
            _ = try await services.accounts.signInWithApple(credential, currentHouseholdID: household.id)
            isSignedInWithApple = true
        } catch {
            appleSignInFailed(error)
        }
    }

    func appleSignInFailed(_ error: Error) {
        alert = AlertMessage(title: "Couldn't sign in", error: error)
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

    /// Accounts tied to an Apple ID must sign in with Apple once more to confirm the deletion.
    var deletionNeedsApple: Bool { isSignedInWithApple == true }

    func deleteAccount(apple: AppleCredential?) async {
        isDeletingAccount = true
        defer { isDeletingAccount = false }
        do {
            try await services.accounts.deleteAccount(member: member, apple: apple)
            session.signOut()
        } catch {
            alert = AlertMessage(title: "Couldn't delete your account", error: error)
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
