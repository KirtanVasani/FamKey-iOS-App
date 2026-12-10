import Foundation
import Observation

/// Who is using the app on this phone and which family they belong to. Saved between launches.
@Observable
@MainActor
final class SessionStore {
    private(set) var household: Household?
    private(set) var member: Member?

    private let defaults: UserDefaults
    private static let householdKey = "session.household"
    private static let memberKey = "session.member"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        household = Self.load(Household.self, key: Self.householdKey, from: defaults)
        member = Self.load(Member.self, key: Self.memberKey, from: defaults)
    }

    func signIn(household: Household, member: Member) {
        self.household = household
        self.member = member
        save(household, key: Self.householdKey)
        save(member, key: Self.memberKey)
    }

    func update(member: Member) {
        self.member = member
        save(member, key: Self.memberKey)
    }

    func signOut() {
        household = nil
        member = nil
        defaults.removeObject(forKey: Self.householdKey)
        defaults.removeObject(forKey: Self.memberKey)
    }

    private func save<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        }
    }

    private static func load<T: Decodable>(_ type: T.Type, key: String, from defaults: UserDefaults) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
