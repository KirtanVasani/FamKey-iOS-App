import Foundation
import Testing
@testable import FamKey

struct EmailAddressTests {
    @Test func basicChecks() {
        #expect(EmailAddress.isValid("kirtan@gmail.com"))
        #expect(EmailAddress.isValid("  Kirtan@Gmail.COM "))
        #expect(EmailAddress.cleaned("  Kirtan@Gmail.COM ") == "kirtan@gmail.com")
        #expect(!EmailAddress.isValid("kirtan"))
        #expect(!EmailAddress.isValid("kirtan@gmail"))
        #expect(!EmailAddress.isValid("@gmail.com"))
        #expect(!EmailAddress.isValid("kir tan@gmail.com"))
        #expect(!EmailAddress.isValid("a@b@c.com"))
        #expect(EmailAddress.problem(with: "") == nil)
        #expect(EmailAddress.problem(with: "kirtan@") != nil)
        #expect(EmailAddress.passwordProblem("12345") != nil)
        #expect(EmailAddress.passwordProblem("123456") == nil)
    }
}

@MainActor
struct EmailSignInTests {
    private func makeSession() -> SessionStore {
        SessionStore(defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)") ?? .standard)
    }

    private func services(_ accounts: FakeAccountService) -> AppServices {
        var services = AppServices.local(TestData.backend())
        services.mode = .firebase
        services.accounts = accounts
        return services
    }

    @Test func sheetNeedsAValidEmailAndPassword() {
        let viewModel = EmailSignInViewModel(accounts: FakeAccountService()) { _, _, _ in }
        #expect(!viewModel.canSubmit)
        viewModel.email = "kirtan@gmail"
        viewModel.password = "secret1"
        #expect(viewModel.emailProblem != nil)
        #expect(!viewModel.canSubmit)
        viewModel.email = "kirtan@gmail.com"
        #expect(viewModel.canSubmit)
        viewModel.mode = .create
        viewModel.password = "123"
        #expect(viewModel.passwordHint?.isProblem == true)
        #expect(!viewModel.canSubmit)
    }

    @Test func myEmailOpensMyFamily() async {
        let accounts = FakeAccountService()
        await accounts.addEmailAccount("kirtan@gmail.com", password: "secret1", family: RestoredSession(household: DemoData.household, member: DemoData.dad))
        let session = makeSession()
        let onboarding = OnboardingViewModel(services: services(accounts), session: session)
        let sheet = onboarding.makeEmailSignIn()
        sheet.email = " Kirtan@Gmail.com"
        sheet.password = "secret1"

        await sheet.submit()

        #expect(sheet.isFinished)
        #expect(session.member == DemoData.dad)
    }

    @Test func wrongPasswordStaysOnTheSheet() async {
        let accounts = FakeAccountService()
        await accounts.addEmailAccount("kirtan@gmail.com", password: "secret1", family: nil)
        let session = makeSession()
        let onboarding = OnboardingViewModel(services: services(accounts), session: session)
        let sheet = onboarding.makeEmailSignIn()
        sheet.email = "kirtan@gmail.com"
        sheet.password = "wrong12"

        await sheet.submit()

        #expect(!sheet.isFinished)
        #expect(sheet.errorMessage == FamKeyError.wrongEmailOrPassword.errorDescription)
        #expect(session.member == nil)
        #expect(onboarding.step == .signIn)
    }

    @Test func newEmailIsOfferedJoinOrCreate() async {
        let accounts = FakeAccountService()
        let onboarding = OnboardingViewModel(services: services(accounts), session: makeSession())
        let sheet = onboarding.makeEmailSignIn()
        sheet.mode = .create
        sheet.email = "mom@gmail.com"
        sheet.password = "secret1"

        await sheet.submit()

        #expect(sheet.isFinished)
        #expect(onboarding.step == .details)
    }

    @Test func forgotPasswordSendsAResetEmail() async {
        let accounts = FakeAccountService()
        let sheet = EmailSignInViewModel(accounts: accounts) { _, _, _ in }
        await sheet.resetPassword()
        #expect(sheet.errorMessage != nil, "Asks for the email first")

        sheet.email = "kirtan@gmail.com"
        await sheet.resetPassword()
        #expect(await accounts.passwordResets == ["kirtan@gmail.com"])
        #expect(sheet.infoMessage != nil)
    }

    @Test func profileAddsAnEmailAndDeletesWithThePassword() async {
        let accounts = FakeAccountService()
        let session = makeSession()
        session.signIn(household: DemoData.household, member: DemoData.dad)
        let profile = HouseholdViewModel(household: DemoData.household, member: DemoData.dad, services: services(accounts), session: session)
        await profile.loadAccount()
        #expect(profile.canAddSignIn)

        let sheet = profile.makeEmailLink()
        #expect(!sheet.allowsSignIn)
        sheet.email = "kirtan@gmail.com"
        sheet.password = "secret1"
        await sheet.submit()

        #expect(profile.account == .email("kirtan@gmail.com"))
        #expect(profile.logOutMessage.contains("kirtan@gmail.com"))

        await profile.deleteEmailAccount(password: "nope123")
        #expect(profile.alert != nil)
        #expect(session.member != nil)

        await profile.deleteEmailAccount(password: "secret1")
        #expect(await accounts.deletedMemberIDs == [DemoData.dad.id])
        #expect(session.member == nil)
    }
}
