import Foundation

/// Live list of a family's cars, plus admin edits.
protocol CarRepository: Sendable {
    /// Yields the current list right away, then again after every change (a "listener").
    func cars(in householdID: String) -> AsyncThrowingStream<[Car], Error>
    func addCar(_ car: Car, keys: [CarKey]) async throws
    func updateCar(_ car: Car) async throws
    func deleteCar(id: String, in householdID: String) async throws
}
