import Foundation

extension InMemoryBackend: KeyRepository {
    nonisolated func keys(in householdID: String) -> AsyncThrowingStream<[CarKey], Error> {
        observe { state in
            let carIDs = state.carIDs(in: householdID)
            return state.keys.filter { carIDs.contains($0.carId) }
        }
    }

    func addKey(_ key: CarKey, in householdID: String) async throws {
        mutate { state, _ in state.keys.append(key) }
    }

    func updateKey(_ key: CarKey, in householdID: String) async throws {
        try mutate { state, _ in
            guard let index = state.keys.firstIndex(where: { $0.id == key.id }) else { throw FamKeyError.notFound }
            state.keys[index] = key
        }
    }

    func deleteKey(id: String, in householdID: String) async throws {
        mutate { state, _ in state.keys.removeAll { $0.id == id } }
    }

    func handOff(keyID: String, to holder: KeyHolder, by member: Member) async throws {
        try mutate { state, now in
            guard let index = state.keys.firstIndex(where: { $0.id == keyID }) else { throw FamKeyError.notFound }
            let key = state.keys[index]
            try KeyRules.checkCanHandOff(key, by: member, to: holder)
            state.keys[index].holder = holder

            // Handing off the key of the car you're driving means you're done with it.
            if let tripIndex = state.trips.firstIndex(where: { $0.carId == key.carId && $0.isActive && $0.memberId == member.id }) {
                state.trips[tripIndex].endedAt = now
                state.trips[tripIndex].keyReturnedTo = state.describe(holder)
                if let carIndex = state.cars.firstIndex(where: { $0.id == key.carId }) {
                    state.cars[carIndex].status = .available
                }
            }
        }
    }
}
