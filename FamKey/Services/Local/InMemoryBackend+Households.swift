import Foundation

extension InMemoryBackend: HouseholdRepository {
    func createHousehold(name: String, adminName: String) async throws -> (Household, Member) {
        mutate { state, _ in
            var code = InviteCode.generate()
            while state.households.contains(where: { $0.inviteCode == code }) {
                code = InviteCode.generate()
            }
            let household = Household(id: UUID().uuidString, name: name, inviteCode: code)
            let admin = Member(id: UUID().uuidString, householdId: household.id, displayName: adminName, role: .admin)
            state.households.append(household)
            state.members.append(admin)
            return (household, admin)
        }
    }

    func joinHousehold(inviteCode: String, displayName: String) async throws -> (Household, Member) {
        let code = InviteCode.normalize(inviteCode)
        return try mutate { state, _ in
            guard let household = state.households.first(where: { $0.inviteCode == code }) else {
                throw FamKeyError.householdNotFound
            }
            let member = Member(id: UUID().uuidString, householdId: household.id, displayName: displayName, role: .member)
            state.members.append(member)
            return (household, member)
        }
    }

    nonisolated func household(id householdID: String) -> AsyncThrowingStream<Household, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    for try await household in observe({ $0.households.first { $0.id == householdID } }) {
                        guard let household else { throw FamKeyError.householdNotFound }
                        continuation.yield(household)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func updateKeyPlaces(_ places: [String], in householdID: String) async throws {
        try mutate { state, _ in
            guard let index = state.households.firstIndex(where: { $0.id == householdID }) else {
                throw FamKeyError.householdNotFound
            }
            state.households[index].keyPlaces = places
        }
    }

    nonisolated func members(in householdID: String) -> AsyncThrowingStream<[Member], Error> {
        observe { state in
            state.members
                .filter { $0.householdId == householdID }
                .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
        }
    }

    func updateMember(_ member: Member) async throws {
        try mutate { state, _ in
            guard let index = state.members.firstIndex(where: { $0.id == member.id }) else { throw FamKeyError.notFound }
            state.members[index] = member
        }
    }

    func leaveHousehold(member: Member) async throws {
        mutate { state, _ in
            state.members.removeAll { $0.id == member.id }
            let remaining = state.members.filter { $0.householdId == member.householdId }
            // Never leave a family without an admin.
            if !remaining.contains(where: \.isAdmin), let next = remaining.first,
               let index = state.members.firstIndex(where: { $0.id == next.id }) {
                state.members[index].role = .admin
            }
        }
    }
}
