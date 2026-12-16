import Foundation
import Testing
@testable import FamKey

@MainActor
struct GoogleSignInTests {
    private func makeSession() -> SessionStore {
        SessionStore(defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)") ?? .standard)
    }

    private func services(_ accounts: FakeAccountService, google email: String?) -> AppServices {
        var services = AppServices.local(TestData.backend())
        services.mode = .firebase
        services.accounts = accounts
        services.google = FakeGoogleAuthorizer(email: email)
        return services
    }

    @Test func myGoogleAccountOpensMyFamily() async {
        let accounts = FakeAccountService()
        await accounts.setFamily(RestoredSession(household: DemoData.household, member: DemoData.dad), forGoogle: "kirtan@gmail.com")
        let session = makeSession()
        let viewModel = OnboardingViewModel(services: services(accounts, google: "kirtan@gmail.com"), session: session)
        #expect(viewModel.step == .signIn)

        await viewModel.signInWithGoogle()

        #expect(session.member == DemoData.dad)
        #expect(session.household == DemoData.household)
    }

    @Test func anotherGoogleAccountIsOfferedJoinOrCreate() async {
        let accounts = FakeAccountService()
        await accounts.setFamily(RestoredSession(household: DemoData.household, member: DemoData.dad), forGoogle: "kirtan@gmail.com")
        let session = makeSession()
        let viewModel = OnboardingViewModel(services: services(accounts, google: "someone@gmail.com"), session: session)

        await viewModel.signInWithGoogle()

        #expect(session.member == nil)
        #expect(viewModel.step == .details)
    }

    @Test func closingGooglesScreenChangesNothing() async {
        let accounts = FakeAccountService()
        let viewModel = OnboardingViewModel(services: services(accounts, google: nil), session: makeSession())

        await viewModel.signInWithGoogle()

        #expect(viewModel.step == .signIn)
        #expect(viewModel.alert == nil)
        #expect(await accounts.googleSignIns.isEmpty)
    }

    @Test func profileConnectsGoogleToThisFamily() async {
        let accounts = FakeAccountService(phoneNumber: "+919833170797")
        let session = makeSession()
        session.signIn(household: DemoData.household, member: DemoData.dad)
        let viewModel = HouseholdViewModel(household: DemoData.household, member: DemoData.dad, services: services(accounts, google: "kirtan@gmail.com"), session: session)
        await viewModel.loadAccount()
        #expect(!viewModel.isGoogleAccount)
        #expect(viewModel.logOutMessage.contains(DemoData.household.inviteCode))

        await viewModel.connectGoogle()

        #expect(await accounts.googleSignIns.map(\.householdID) == [DemoData.householdID])
        #expect(viewModel.account == .google(email: "kirtan@gmail.com"))
        #expect(viewModel.logOutMessage.contains("kirtan@gmail.com"))
    }

    @Test func deletingAGoogleAccountAsksGoogleAgain() async {
        let accounts = FakeAccountService()
        _ = try? await accounts.signIn(withGoogle: GoogleTokens(idToken: "kirtan@gmail.com", accessToken: "a"), currentHouseholdID: DemoData.householdID)
        let session = makeSession()
        session.signIn(household: DemoData.household, member: DemoData.dad)
        let viewModel = HouseholdViewModel(household: DemoData.household, member: DemoData.dad, services: services(accounts, google: "kirtan@gmail.com"), session: session)
        await viewModel.loadAccount()

        await viewModel.deleteGoogleAccount()

        #expect(await accounts.reauthentications.count == 1)
        #expect(await accounts.deletedMemberIDs == [DemoData.dad.id])
        #expect(session.member == nil)
    }
}
