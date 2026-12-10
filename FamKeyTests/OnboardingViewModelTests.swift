import Foundation
import Testing
@testable import FamKey

@MainActor
struct OnboardingViewModelTests {
    private func makeSession() -> SessionStore {
        let suite = "test-\(UUID().uuidString)"
        return SessionStore(defaults: UserDefaults(suiteName: suite) ?? .standard)
    }

    @Test func joiningSignsIn() async {
        let session = makeSession()
        let viewModel = OnboardingViewModel(services: .local(TestData.backend()), session: session)
        viewModel.displayName = "Kirtan"
        viewModel.inviteCode = "demo42"
        #expect(viewModel.canContinue)

        await viewModel.submit()

        #expect(session.household?.id == DemoData.householdID)
        #expect(session.member?.displayName == "Kirtan")
    }

    @Test func wrongCodeShowsError() async {
        let session = makeSession()
        let viewModel = OnboardingViewModel(services: .local(TestData.backend()), session: session)
        viewModel.displayName = "Kirtan"
        viewModel.inviteCode = "ZZZZZZ"

        await viewModel.submit()

        #expect(session.member == nil)
        #expect(viewModel.alert != nil)
    }

    @Test func needsNameAndFullCode() {
        let viewModel = OnboardingViewModel(services: .local(TestData.backend()), session: makeSession())
        viewModel.inviteCode = "DEMO42"
        #expect(!viewModel.canContinue)
        viewModel.displayName = "K"
        viewModel.inviteCode = "DEMO4"
        #expect(!viewModel.canContinue)
    }
}
