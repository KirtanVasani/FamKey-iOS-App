import Foundation
import Testing
@testable import FamKey

@MainActor
struct AppleSignInTests {
    private func makeSession() -> SessionStore {
        SessionStore(defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)") ?? .standard)
    }

    private func services(_ accounts: FakeAccountService, mode: BackendMode = .firebase) -> AppServices {
        var services = AppServices.local(TestData.backend())
        services.accounts = accounts
        services.mode = mode
        return services
    }

    @Test func onlineFamiliesStartWithSignIn() {
        let online = OnboardingViewModel(services: services(FakeAccountService()), session: makeSession())
        #expect(online.step == .signIn)
        #expect(!online.canSkipAppleSignIn)

        let onDevice = OnboardingViewModel(services: .local(TestData.backend()), session: makeSession())
        #expect(onDevice.step == .details)
    }

    @Test func newAppleAccountGoesToDetailsWithName() async {
        let accounts = FakeAccountService()
        let viewModel = OnboardingViewModel(services: services(accounts), session: makeSession())

        await viewModel.signInWithApple(.test(givenName: "Kirtan"))

        #expect(viewModel.step == .details)
        #expect(viewModel.displayName == "Kirtan")
        #expect(await accounts.householdIDs == [nil])
    }

    @Test func typedNameIsKept() async {
        let viewModel = OnboardingViewModel(services: services(FakeAccountService()), session: makeSession())
        viewModel.displayName = "Kiru"
        await viewModel.signInWithApple(.test(givenName: "Kirtan"))
        #expect(viewModel.displayName == "Kiru")
    }

    @Test func existingAccountRestoresFamily() async {
        let restored = RestoredSession(household: DemoData.household, member: DemoData.mom)
        let session = makeSession()
        let viewModel = OnboardingViewModel(services: services(FakeAccountService(result: .success(restored))), session: session)

        await viewModel.signInWithApple(.test())

        #expect(session.household == DemoData.household)
        #expect(session.member == DemoData.mom)
    }

    @Test func failureShowsAlertAndStays() async {
        let viewModel = OnboardingViewModel(
            services: services(FakeAccountService(result: .failure(FamKeyError.offline))),
            session: makeSession()
        )
        await viewModel.signInWithApple(.test())
        #expect(viewModel.step == .signIn)
        #expect(viewModel.alert?.message == FamKeyError.offline.errorDescription)
    }

    @Test func alreadySignedInSkipsToDetails() async {
        let viewModel = OnboardingViewModel(services: services(FakeAccountService(signedIn: true)), session: makeSession())
        await viewModel.checkExistingAccount()
        #expect(viewModel.step == .details)
    }

    @Test func skippingOnlyWorksOnEmulator() {
        let firebase = OnboardingViewModel(services: services(FakeAccountService()), session: makeSession())
        firebase.skipAppleSignIn()
        #expect(firebase.step == .signIn)

        let emulator = OnboardingViewModel(services: services(FakeAccountService(), mode: .emulator), session: makeSession())
        emulator.skipAppleSignIn()
        #expect(emulator.step == .details)
    }

    @Test func familyTabLinksToCurrentFamily() async {
        let accounts = FakeAccountService()
        let viewModel = HouseholdViewModel(
            household: DemoData.household, member: DemoData.mom,
            services: services(accounts), session: makeSession()
        )
        await viewModel.loadAccount()
        #expect(viewModel.isSignedInWithApple == false)

        await viewModel.signInWithApple(.test())

        #expect(viewModel.isSignedInWithApple == true)
        #expect(await accounts.householdIDs == [DemoData.householdID])
    }

    @Test func familyTabHidesAccountWhenOnDevice() async {
        let viewModel = HouseholdViewModel(
            household: DemoData.household, member: DemoData.mom,
            services: .local(TestData.backend()), session: makeSession()
        )
        await viewModel.loadAccount()
        #expect(!viewModel.showsAccountSection)
        #expect(viewModel.isSignedInWithApple == nil)
    }

    @Test func nonceHashIsStable() {
        #expect(AppleNonce.sha256("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        #expect(AppleNonce.make().count == 32)
        #expect(AppleNonce.make() != AppleNonce.make())
    }
}
