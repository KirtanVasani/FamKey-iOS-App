import FirebaseFirestore
import Foundation

extension FirestoreBackend: KeyRepository {
    func keys(in householdID: String) -> AsyncThrowingStream<[CarKey], Error> {
        listen({ self.keys(householdID) }) { documents in
            documents.compactMap(FirestoreFields.key)
        }
    }

    func addKey(_ key: CarKey, in householdID: String) async throws {
        do {
            try await keys(householdID).document(key.id).setData(FirestoreFields.keyData(key))
        } catch {
            throw Self.friendly(error)
        }
    }

    func updateKey(_ key: CarKey, in householdID: String) async throws {
        do {
            try await keys(householdID).document(key.id).updateData(FirestoreFields.keyData(key))
        } catch {
            throw Self.friendly(error)
        }
    }

    func deleteKey(id: String, in householdID: String) async throws {
        do {
            try await keys(householdID).document(id).delete()
        } catch {
            throw Self.friendly(error)
        }
    }

    func handOff(keyID: String, to holder: KeyHolder, by member: Member) async throws {
        let householdID = member.householdId
        let keyRef = keys(householdID).document(keyID)
        let now = Date()

        try await transaction { transaction in
            // Reads first (Firestore requires all reads before any writes).
            guard let key = FirestoreFields.key(try transaction.getDocument(keyRef)) else { throw FamKeyError.notFound }
            try KeyRules.checkCanHandOff(key, by: member, to: holder)

            let carRef = self.cars(householdID).document(key.carId)
            let car = try transaction.getDocument(carRef)
            let endsTrip = FirestoreFields.driverID(car) == member.id
            let tripID = FirestoreFields.activeTripID(car)
            let description = try self.describe(holder, householdID: householdID, in: transaction)

            // Writes.
            transaction.updateData(FirestoreFields.holderData(holder), forDocument: keyRef)
            // Handing off the key of the car you're driving means you're done with it.
            if endsTrip, let tripID {
                transaction.updateData(
                    ["endedAt": Timestamp(date: now), "keyReturnedTo": description],
                    forDocument: self.trips(householdID).document(tripID)
                )
                transaction.updateData(
                    ["status": CarStatus.available.rawValue, "activeTripId": NSNull(), "driverId": NSNull()],
                    forDocument: carRef
                )
            }
        }
    }

    /// "7th floor hook" or "With Mom", read inside the transaction.
    func describe(_ holder: KeyHolder, householdID: String, in transaction: Transaction) throws -> String {
        switch holder {
        case .place(let name):
            return name
        case .member(let id):
            let snapshot = try transaction.getDocument(members(householdID).document(id))
            return "With \(FirestoreFields.member(snapshot, householdID: householdID)?.displayName ?? "a family member")"
        }
    }
}
