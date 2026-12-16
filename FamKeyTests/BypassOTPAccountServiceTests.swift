import Foundation
import Testing
@testable import FamKey

@MainActor
struct BypassOTPAccountServiceTests {
    @Test func zeroZeroZeroZeroSignsIn() async throws {
        let service = BypassOTPAccountService(wrapping: FakeAccountService())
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
        let wrapped = FakeAccountService()
        let service = BypassOTPAccountService(wrapping: wrapped)
        _ = try? await service.sendCode(to: "+919167990251")
        await #expect(throws: FamKeyError.wrongCode) {
            _ = try await service.signIn(with: PhoneVerification(verificationID: "otp-bypass", code: "1234"), currentHouseholdID: nil)
        }
        #expect(await wrapped.numberSignIns.isEmpty)
    }

    @Test func eachNumberGetsItsOwnFamily() async throws {
        let wrapped = FakeAccountService()
        await wrapped.setFamily(RestoredSession(household: DemoData.household, member: DemoData.dad), for: "+919833170797")
        let service = BypassOTPAccountService(wrapping: wrapped)

        let mine = try await service.signIn(with: PhoneVerification(verificationID: "otp-bypass", code: "0000", phoneNumber: "+919833170797"), currentHouseholdID: nil)
        #expect(mine?.member == DemoData.dad)

        try await service.signOut()
        let someoneElse = try await service.signIn(with: PhoneVerification(verificationID: "otp-bypass", code: "0000", phoneNumber: "+919167990251"), currentHouseholdID: nil)
        #expect(someoneElse == nil, "Another number is offered Join or Create")
        #expect(await service.signedInPhoneNumber() == "+919167990251")
    }

    @Test func deletingGoesToTheRealService() async throws {
        let wrapped = FakeAccountService()
        let service = BypassOTPAccountService(wrapping: wrapped)
        let id = try await service.sendCode(to: "+919167990251")
        _ = try await service.signIn(with: PhoneVerification(verificationID: id, code: "0000"), currentHouseholdID: nil)

        try await service.deleteAccount(member: DemoData.dad, verification: PhoneVerification(verificationID: id, code: "0000"))

        let deletions = await wrapped.deletions
        #expect(deletions.map(\.memberID) == [DemoData.dad.id])
        #expect(deletions.first?.verification == nil, "Number-only accounts need no SMS to delete")
    }
}
