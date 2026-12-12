import FirebaseFirestore
import Foundation

extension FirestoreBackend: CarRepository {
    func cars(in householdID: String) -> AsyncThrowingStream<[Car], Error> {
        listen({ self.cars(householdID) }) { documents in
            documents.compactMap { FirestoreFields.car($0, householdID: householdID) }
        }
    }

    func addCar(_ car: Car, keys newKeys: [CarKey]) async throws {
        let batch = db.batch()
        batch.setData(FirestoreFields.newCarData(car), forDocument: cars(car.householdId).document(car.id))
        for key in newKeys {
            batch.setData(FirestoreFields.keyData(key), forDocument: keys(car.householdId).document(key.id))
        }
        do {
            try await batch.commit()
        } catch {
            throw Self.friendly(error)
        }
    }

    func updateCar(_ car: Car) async throws {
        let ref = cars(car.householdId).document(car.id)
        try await transaction { transaction in
            let snapshot = try transaction.getDocument(ref)
            guard snapshot.exists else { throw FamKeyError.notFound }
            var fields: [String: Any] = [
                "name": car.name,
                "plate": car.plate,
                "photoURL": car.photoURL?.absoluteString ?? NSNull(),
                "kind": car.kind.rawValue,
                "make": car.make,
                "model": car.model,
                "nickname": car.nickname,
            ]
            // "In use" belongs to trips; editing a car must not overwrite it.
            if FirestoreFields.activeTripID(snapshot) == nil {
                fields["status"] = car.status.rawValue
            }
            transaction.updateData(fields, forDocument: ref)
        }
    }

    func deleteCar(id: String, in householdID: String) async throws {
        do {
            let carRef = cars(householdID).document(id)
            guard FirestoreFields.activeTripID(try await carRef.getDocument()) == nil else {
                throw FamKeyError.carInUseCannotDelete
            }
            let carKeys = try await keys(householdID).whereField("carId", isEqualTo: id).getDocuments()
            let carReservations = try await reservations(householdID).whereField("carId", isEqualTo: id).getDocuments()

            let batch = db.batch()
            carKeys.documents.forEach { batch.deleteDocument($0.reference) }
            carReservations.documents.forEach { batch.deleteDocument($0.reference) }
            batch.deleteDocument(carRef)
            try await batch.commit()
        } catch {
            throw Self.friendly(error)
        }
    }
}
