import Foundation

protocol KeyRepository: Sendable {
    func keys(in householdID: String) -> AsyncThrowingStream<[CarKey], Error>
    func addKey(_ key: CarKey, in householdID: String) async throws
    func updateKey(_ key: CarKey, in householdID: String) async throws
    func deleteKey(id: String, in householdID: String) async throws
    /// Moves a key to a person or place. If the person handing it off is driving that car, their trip ends.
    /// The household comes from `member.householdId`.
    func handOff(keyID: String, to holder: KeyHolder, by member: Member) async throws
}
