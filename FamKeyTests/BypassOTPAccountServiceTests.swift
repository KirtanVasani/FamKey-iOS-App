import Foundation
import Testing
@testable import FamKey

@MainActor
struct BypassOTPAccountServiceTests {
    private func makeService(_ wrapped: FakeAccountService = FakeAccountService()) -> BypassOTPAccountService {
        BypassOTPAccountService(wrapping: wrapped, defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)") ?? .standard)
    }

    @Test func zeroZeroZeroZeroSignsIn() async throws {
        let service = makeService()
        var received: PhoneVerification?
        let viewModel = PhoneSignInViewModel(accounts: service) { received = $0 }
        #expect(viewModel.codeLength == 4)

        viewModel.number = "91679 90251"
        await viewModel.sendCode()
        #expect(viewModel.step == .enterCode)
        viewModel.code = "000000"
        #expect(viewModel.code == "0000", "Extra digits are cut to the 4-digit code")
        await viewModel.verify()

        let verification = try #require(received)
        #expect(try await service.signIn(with: verification, currentHouseholdID: nil) == nil)
        #expect(await service.signedInPhoneNumber() == "+919167990251")
    }

    @Test func otherCodesAreRefused() async {
        let service = makeService()
        _ = try? await service.sendCode(to: "+919167990251")
        await #expect(throws: FamKeyError.wrongCode) {
            _ = try await service.signIn(with: PhoneVerification(verificationID: "otp-bypass", code: "1234"), currentHouseholdID: nil)
        }
        #expect(await service.signedInPhoneNumber() == nil)
    }

    @Test func deletingGoesToTheRealServiceAndForgetsTheNumber() async throws {
        let wrapped = FakeAccountService()
        let service = makeService(wrapped)
        let id = try await service.sendCode(to: "+919167990251")
        _ = try await service.signIn(with: PhoneVerification(verificationID: id, code: "0000"), currentHouseholdID: nil)

        try await service.deleteAccount(member: DemoData.dad, verification: PhoneVerification(verificationID: id, code: "0000"))

        let deletions = await wrapped.deletions
        #expect(deletions.map(\.memberID) == [DemoData.dad.id])
        #expect(deletions.first?.verification == nil, "The anonymous Firebase account needs no SMS to delete")
        #expect(await service.signedInPhoneNumber() == nil)
    }
}
