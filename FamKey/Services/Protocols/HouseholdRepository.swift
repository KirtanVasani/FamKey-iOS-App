import Foundation

/// Creating, joining and leaving a family, and the list of its members.
protocol HouseholdRepository: Sendable {
    func createHousehold(name: String, adminName: String) async throws -> (Household, Member)
    func joinHousehold(inviteCode: String, displayName: String) async throws -> (Household, Member)
    func members(in householdID: String) -> AsyncThrowingStream<[Member], Error>
    func updateMember(_ member: Member) async throws
    func leaveHousehold(member: Member) async throws
}
