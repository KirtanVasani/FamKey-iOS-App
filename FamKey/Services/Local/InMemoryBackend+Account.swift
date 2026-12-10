import Foundation

extension InMemoryBackend {
    /// The on-device version of deleting an account. See `AccountService.deleteAccount`.
    func deleteAccountData(member: Member) throws {
        try mutate { state, _ in
            let householdID = member.householdId
            let carIDs = state.carIDs(in: householdID)
            try AccountDeletionRules.validate(
                isDrivingACar: state.trips.contains { $0.memberId == member.id && $0.isActive && carIDs.contains($0.carId) },
                isHoldingAKey: state.keys.contains { $0.holder == .member(id: member.id) && carIDs.contains($0.carId) }
            )

            state.reservations.removeAll { $0.memberId == member.id && carIDs.contains($0.carId) }
            state.members.removeAll { $0.id == member.id }
            let remaining = state.members.filter { $0.householdId == householdID }

            if remaining.isEmpty {
                // Last person out: the family goes too.
                state.cars.removeAll { $0.householdId == householdID }
                state.keys.removeAll { carIDs.contains($0.carId) }
                state.trips.removeAll { carIDs.contains($0.carId) }
                state.reservations.removeAll { carIDs.contains($0.carId) }
                state.households.removeAll { $0.id == householdID }
            } else if !remaining.contains(where: \.isAdmin),
                      let index = state.members.firstIndex(where: { $0.id == remaining[0].id }) {
                // Never leave a family without an admin.
                state.members[index].role = .admin
            }
        }
    }
}
