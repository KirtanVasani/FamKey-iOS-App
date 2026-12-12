import Foundation
import Testing
import UIKit
@testable import FamKey

/// Logging out and profile photos.
@MainActor
struct ProfileTests {
    private func makeSession() -> SessionStore {
        SessionStore(defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)") ?? .standard)
    }

    @Test func logOutSignsOutAndClearsTheSession() async {
        let accounts = FakeAccountService(phoneNumber: "+919167990251")
        var services = AppServices.local(TestData.backend())
        services.accounts = accounts
        services.mode = .firebase
        let session = makeSession()
        session.signIn(household: DemoData.household, member: DemoData.dad)
        let viewModel = HouseholdViewModel(household: DemoData.household, member: DemoData.dad, services: services, session: session)
        await viewModel.loadAccount()
        #expect(viewModel.logOutMessage.contains("phone number"))

        await viewModel.logOut()

        #expect(await accounts.signOutCount == 1)
        #expect(session.member == nil)
        #expect(session.household == nil)
    }

    @Test func bypassLogOutComesBackToTheSameFamily() async throws {
        let wrapped = FakeAccountService()
        await wrapped.setCurrentSession(RestoredSession(household: DemoData.household, member: DemoData.mom))
        let bypass = BypassOTPAccountService(wrapping: wrapped, defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)") ?? .standard)
        let id = try await bypass.sendCode(to: "+919167990251")
        _ = try await bypass.signIn(with: PhoneVerification(verificationID: id, code: "0000"), currentHouseholdID: DemoData.householdID)

        try await bypass.signOut()
        #expect(await bypass.signedInPhoneNumber() == nil)

        let again = try await bypass.sendCode(to: "+919167990251")
        let restored = try await bypass.signIn(with: PhoneVerification(verificationID: again, code: "0000"), currentHouseholdID: nil)
        #expect(restored?.member == DemoData.mom)
    }

    @Test func photosAreShrunkToASmallSquare() throws {
        let big = UIGraphicsImageRenderer(size: CGSize(width: 3000, height: 2000)).image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 3000, height: 2000))
        }
        let data = try #require(AvatarImage.prepared(from: big))
        let image = try #require(UIImage(data: data))
        #expect(image.size == CGSize(width: 320, height: 320))
        #expect(data.count <= AvatarImage.maxBytes)
    }

    @Test func photoIsSavedForTheFamilyAndCanBeRemoved() async throws {
        let backend = TestData.backend()
        let session = makeSession()
        session.signIn(household: DemoData.household, member: DemoData.dad)
        let viewModel = HouseholdViewModel(household: DemoData.household, member: DemoData.dad, services: .local(backend), session: session)
        let image = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 400)).image { context in
            UIColor.systemPink.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 400, height: 400))
        }

        await viewModel.setPhoto(image)
        #expect(await backend.snapshot().members.first { $0.id == DemoData.dad.id }?.photo != nil)
        #expect(session.member?.photo != nil)

        await viewModel.setPhoto(nil)
        #expect(await backend.snapshot().members.first { $0.id == DemoData.dad.id }?.photo == nil)
    }
}
