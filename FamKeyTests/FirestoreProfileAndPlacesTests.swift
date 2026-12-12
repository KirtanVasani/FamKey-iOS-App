import FirebaseFirestore
import Foundation
import Testing
@testable import FamKey

/// Key places and profile photos against the emulator's security rules. Skipped unless FAMKEY_EMULATOR=1.
@Suite(.enabled(if: Emulator.isEnabled), .serialized)
struct FirestoreProfileAndPlacesTests {
    @Test func adminsEditKeyPlacesAndEveryoneSeesThem() async throws {
        let admin = try Emulator.person()
        let (household, _) = try await admin.createHousehold(name: "Family", adminName: "Dad")
        #expect(household.keyPlaces.isEmpty)
        let mom = try Emulator.person()
        _ = try await mom.joinHousehold(inviteCode: household.inviteCode, displayName: "Mom")

        try await admin.updateKeyPlaces(["Hook by the door", "Office drawer"], in: household.id)

        let seen = FirestoreFields.household(try await mom.household(household.id).getDocument(source: .server))
        #expect(seen?.keyPlaces == ["Hook by the door", "Office drawer"])
        await #expect(throws: FamKeyError.noAccess) {
            try await mom.updateKeyPlaces(["Mom's bag"], in: household.id)
        }
    }

    @Test func membersSetAndRemoveTheirOwnPhoto() async throws {
        let admin = try Emulator.person()
        let (household, _) = try await admin.createHousehold(name: "Family", adminName: "Dad")
        let mom = try Emulator.person()
        var (_, momMember) = try await mom.joinHousehold(inviteCode: household.inviteCode, displayName: "Mom")

        momMember.photo = Data(repeating: 7, count: 20_000)
        try await mom.updateMember(momMember)
        let withPhoto = try await Emulator.server(admin.members(household.id))
            .compactMap { FirestoreFields.member($0, householdID: household.id) }
        #expect(withPhoto.first { $0.id == momMember.id }?.photo?.count == 20_000)

        momMember.photo = nil
        try await mom.updateMember(momMember)
        let server = try await Emulator.server(admin.members(household.id))
        #expect(server.first { $0.documentID == momMember.id }?.data()["photo"] == nil)
    }

    @Test func hugePhotosAreRefused() async throws {
        let admin = try Emulator.person()
        var (_, member) = try await admin.createHousehold(name: "Family", adminName: "Dad")
        member.photo = Data(repeating: 1, count: 400_000)
        await #expect(throws: FamKeyError.noAccess) {
            try await admin.updateMember(member)
        }
    }

    @Test func logOutThenBackInFindsTheFamily() async throws {
        let phone = try Emulator.person()
        let (household, member) = try await phone.createHousehold(name: "Family", adminName: "Dad")
        let restored = try await phone.sessionForCurrentAccount()
        #expect(restored?.household.id == household.id)
        #expect(restored?.member.id == member.id)
    }
}
