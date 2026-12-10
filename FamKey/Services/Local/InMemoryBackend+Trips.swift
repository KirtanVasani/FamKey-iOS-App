import Foundation

extension InMemoryBackend: TripRepository {
    nonisolated func activeTrips(in householdID: String) -> AsyncThrowingStream<[Trip], Error> {
        observe { state in
            let carIDs = state.carIDs(in: householdID)
            return state.trips.filter { $0.isActive && carIDs.contains($0.carId) }
        }
    }

    func takeCar(carID: String, keyID: String?, by member: Member) async throws -> Trip {
        try mutate { state, now in
            guard let carIndex = state.cars.firstIndex(where: { $0.id == carID }) else { throw FamKeyError.notFound }
            let activeTrip = state.activeTrip(forCar: carID)
            try TripRules.checkCanTake(
                car: state.cars[carIndex],
                activeTrip: activeTrip,
                member: member,
                driverName: activeTrip.flatMap { state.memberName($0.memberId) }
            )

            let trip = Trip(id: UUID().uuidString, carId: carID, memberId: member.id, startedAt: now, endedAt: nil, keyReturnedTo: nil)
            state.trips.append(trip)
            state.cars[carIndex].status = .inUse
            if let keyID, let keyIndex = state.keys.firstIndex(where: { $0.id == keyID && $0.carId == carID }) {
                state.keys[keyIndex].holder = .member(id: member.id)
            }
            return trip
        }
    }

    func returnCar(carID: String, by member: Member, keyLeftWith holder: KeyHolder) async throws {
        try mutate { state, now in
            let activeTrip = state.activeTrip(forCar: carID)
            try TripRules.checkCanReturn(activeTrip: activeTrip, member: member)
            guard let trip = activeTrip, let tripIndex = state.trips.firstIndex(where: { $0.id == trip.id }) else {
                throw FamKeyError.carNotInUse
            }

            state.trips[tripIndex].endedAt = now
            state.trips[tripIndex].keyReturnedTo = state.describe(holder)
            if let carIndex = state.cars.firstIndex(where: { $0.id == carID }) {
                state.cars[carIndex].status = .available
            }
            for index in state.keys.indices where state.keys[index].carId == carID
                && state.keys[index].holder == .member(id: trip.memberId) {
                state.keys[index].holder = holder
            }
        }
    }
}
