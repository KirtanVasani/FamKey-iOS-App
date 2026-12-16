import Foundation
import Testing
@testable import FamKey

@MainActor
struct PhoneSignInTests {
    private func makeSession() -> SessionStore {
        SessionStore(defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)") ?? .standard)
    }

    private func services(_ accounts: FakeAccountService, mode: BackendMode = .firebase) -> AppServices {
        var services = AppServices.local(TestData.backend())
        services.accounts = accounts
        services.mode = mode
        return services
    }

    // MARK: Phone numbers and codes

    @Test func numbersBecomeInternational() {
        #expect(PhoneNumber.international(countryCode: "+91", number: "98765 43210") == "+919876543210")
        #expect(PhoneNumber.international(countryCode: "91", number: "098765-43210") == "+919876543210")
        #expect(PhoneNumber.international(countryCode: "+1", number: "(415) 555-0100") == "+14155550100")
        #expect(PhoneNumber.international(countryCode: "+91", number: "123") == nil)
        #expect(PhoneNumber.international(countryCode: "", number: "9876543210") == nil)
    }

    @Test func indianNumbersNeedAllTenDigits() {
        #expect(PhoneNumber.international(countryCode: "+91", number: "916799025") == nil, "9 digits is too short")
        #expect(PhoneNumber.international(countryCode: "+91", number: "9167990251") == "+919167990251")
        #expect(PhoneNumber.international(countryCode: "+91", number: "5167990251") == nil, "Indian mobiles start with 6-9")
        #expect(PhoneNumber.problem(countryCode: "+91", number: "5167") == "Mobile numbers here start with 6, 7, 8 or 9.")
        #expect(PhoneNumber.progress(countryCode: "+91", number: "9167990") == "7 of 10 digits")
        #expect(PhoneNumber.progress(countryCode: "+91", number: "9167990251") == nil)
    }

    @Test func typingIsCleanedAsYouGo() {
        #expect(PhoneNumber.cleanNumber("98765 43210 99", countryCode: "+91") == "9876543210", "Stops at 10 digits")
        #expect(PhoneNumber.cleanNumber("+91 98765 43210", countryCode: "+91") == "9876543210", "Pasted with country code")
        #expect(PhoneNumber.cleanNumber("098765 43210", countryCode: "+91") == "9876543210", "Leading 0 from dialling at home")
        #expect(PhoneNumber.cleanNumber("abc-98", countryCode: "+91") == "98")
        #expect(PhoneNumber.cleanCountryCode("091") == "+91")
        #expect(PhoneNumber.cleanCountryCode("+12345") == "+123")
        #expect(PhoneNumber.problem(countryCode: "+", number: "98") == "Enter a country code, like +91.")
    }

    @Test func sheetBlocksShortNumbers() {
        let viewModel = PhoneSignInViewModel(accounts: FakeAccountService()) { _ in }
        viewModel.number = "916799025"
        #expect(!viewModel.canSendCode)
        #expect(viewModel.numberHint?.text == "9 of 10 digits")
        viewModel.number = "91679902512"
        #expect(viewModel.number == "9167990251")
        #expect(viewModel.canSendCode)
        #expect(viewModel.numberHint?.text == nil)
    }

    @Test func codesKeepSixDigits() {
        #expect(PhoneNumber.cleanCode("12 34-56") == "123456")
        #expect(PhoneNumber.cleanCode("1234567") == "123456")
        #expect(PhoneNumber.masked("+919876543210") == "number ending 3210")
    }

    // MARK: The phone sheet

    @Test func sendThenVerify() async {
        let accounts = FakeAccountService()
        var received: PhoneVerification?
        let viewModel = PhoneSignInViewModel(accounts: accounts) { received = $0 }
        #expect(!viewModel.canSendCode)

        viewModel.number = "98765 43210"
        await viewModel.sendCode()
        #expect(viewModel.step == .enterCode)
        #expect(await accounts.sentTo == ["+919876543210"])
        #expect(viewModel.sentToText == "Sent to number ending 3210")

        viewModel.code = "12345"
        #expect(!viewModel.canVerify)
        viewModel.code = "123456"
        await viewModel.verify()
        #expect(received == PhoneVerification(verificationID: "verification-1", code: "123456", phoneNumber: "+919876543210"))
        #expect(viewModel.isFinished)
    }

    @Test func sendFailureStaysOnNumber() async {
        let viewModel = PhoneSignInViewModel(accounts: FakeAccountService(sendFailure: FamKeyError.tooManyAttempts)) { _ in }
        viewModel.number = "9876543210"
        await viewModel.sendCode()
        #expect(viewModel.step == .enterNumber)
        #expect(viewModel.errorMessage == FamKeyError.tooManyAttempts.errorDescription)
    }

    @Test func wrongCodeShowsErrorAndStays() async {
        let viewModel = PhoneSignInViewModel(accounts: FakeAccountService()) { _ in throw FamKeyError.wrongCode }
        viewModel.number = "9876543210"
        await viewModel.sendCode()
        viewModel.code = "000000"
        await viewModel.verify()
        #expect(viewModel.step == .enterCode)
        #expect(!viewModel.isFinished)
        #expect(viewModel.errorMessage == FamKeyError.wrongCode.errorDescription)
    }

    @Test func fixedNumberCannotChange() async {
        let accounts = FakeAccountService()
        let viewModel = PhoneSignInViewModel(accounts: accounts, fixedNumber: "+919876543210") { _ in }
        #expect(viewModel.canSendCode)
        await viewModel.sendCode()
        viewModel.changeNumber()
        #expect(viewModel.step == .enterCode)
        #expect(await accounts.sentTo == ["+919876543210"])
    }

    // MARK: Onboarding

    @Test func onlineFamiliesStartWithSignIn() {
        let online = OnboardingViewModel(services: services(FakeAccountService()), session: makeSession())
        #expect(online.step == .signIn)
        #expect(!online.canSkipSignIn)

        let onDevice = OnboardingViewModel(services: .local(TestData.backend()), session: makeSession())
        #expect(onDevice.step == .details)
    }

    @Test func newNumberGoesToDetails() async throws {
        let accounts = FakeAccountService()
        let viewModel = OnboardingViewModel(services: services(accounts), session: makeSession())
        try await viewModel.signIn(with: PhoneVerification(verificationID: "v", code: "123456"))
        #expect(viewModel.step == .details)
        #expect(await accounts.householdIDs == [nil])
    }

    @Test func existingNumberRestoresFamily() async throws {
        let restored = RestoredSession(household: DemoData.household, member: DemoData.mom)
        let session = makeSession()
        let viewModel = OnboardingViewModel(services: services(FakeAccountService(result: .success(restored))), session: session)
        try await viewModel.signIn(with: PhoneVerification(verificationID: "v", code: "123456"))
        #expect(session.household == DemoData.household)
        #expect(session.member == DemoData.mom)
    }

    @Test func alreadySignedInSkipsToDetails() async {
        let viewModel = OnboardingViewModel(
            services: services(FakeAccountService(phoneNumber: "+919876543210")), session: makeSession()
        )
        await viewModel.checkExistingAccount()
        #expect(viewModel.step == .details)
    }

    @Test func skippingOnlyWorksOnEmulator() {
        let firebase = OnboardingViewModel(services: services(FakeAccountService()), session: makeSession())
        firebase.skipSignIn()
        #expect(firebase.step == .signIn)

        let emulator = OnboardingViewModel(services: services(FakeAccountService(), mode: .emulator), session: makeSession())
        emulator.skipSignIn()
        #expect(emulator.step == .details)
    }

    // MARK: Profile

    @Test func profileLinksNumberToCurrentFamily() async {
        let accounts = FakeAccountService()
        let viewModel = HouseholdViewModel(
            household: DemoData.household, member: DemoData.mom,
            services: services(accounts), session: makeSession()
        )
        await viewModel.loadAccount()
        #expect(viewModel.isSignedIn == false)

        let link = viewModel.makePhoneLink()
        link.number = "9876543210"
        await link.sendCode()
        link.code = "123456"
        await link.verify()

        #expect(viewModel.isSignedIn == true)
        #expect(viewModel.phoneNumber == "+919876543210")
        #expect(await accounts.householdIDs == [DemoData.householdID])
    }

    @Test func profileHidesAccountWhenOnDevice() async {
        let viewModel = HouseholdViewModel(
            household: DemoData.household, member: DemoData.mom,
            services: .local(TestData.backend()), session: makeSession()
        )
        await viewModel.loadAccount()
        #expect(!viewModel.showsAccountSection)
        #expect(viewModel.isSignedIn == nil)
    }

    @Test func deletingWithPhoneNeedsACode() async {
        let accounts = FakeAccountService(phoneNumber: "+919876543210")
        let session = makeSession()
        session.signIn(household: DemoData.household, member: DemoData.dad)
        let viewModel = HouseholdViewModel(household: DemoData.household, member: DemoData.dad, services: services(accounts), session: session)
        await viewModel.loadAccount()
        #expect(viewModel.deletionNeedsCode)

        let confirmation = try? #require(viewModel.makeDeletionConfirmation())
        #expect(confirmation?.fixedNumber == "+919876543210")
        await confirmation?.sendCode()
        confirmation?.code = "654321"
        await confirmation?.verify()

        let deletions = await accounts.deletions
        #expect(deletions.map(\.memberID) == [DemoData.dad.id])
        #expect(deletions.first?.verification?.code == "654321")
        #expect(session.member == nil)
    }
}
