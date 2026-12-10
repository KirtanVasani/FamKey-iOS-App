import Foundation

extension InMemoryBackend: CarRepository {
    nonisolated func cars(in householdID: String) -> AsyncThrowingStream<[Car], Error> {
        observe { state in state.cars.filter { $0.householdId == householdID } }
    }

    func addCar(_ car: Car, keys: [CarKey]) async throws {
        mutate { state, _ in
            state.cars.append(car)
            state.keys.append(contentsOf: keys)
        }
    }

    func updateCar(_ car: Car) async throws {
        try mutate { state, _ in
            guard let index = state.cars.firstIndex(where: { $0.id == car.id }) else { throw FamKeyError.notFound }
            var updated = car
            // Status "in use" is owned by trips; editing a car must not overwrite it.
            if state.activeTrip(forCar: car.id) != nil { updated.status = .inUse }
            state.cars[index] = updated
        }
    }

    func deleteCar(id: String, in householdID: String) async throws {
        try mutate { state, _ in
            guard state.activeTrip(forCar: id) == nil else { throw FamKeyError.carInUseCannotDelete }
            state.cars.removeAll { $0.id == id }
            state.keys.removeAll { $0.carId == id }
            state.reservations.removeAll { $0.carId == id }
        }
    }
}
