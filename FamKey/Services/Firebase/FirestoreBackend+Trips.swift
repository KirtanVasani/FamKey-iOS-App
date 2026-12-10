import FirebaseFirestore
import Foundation

extension FirestoreBackend: TripRepository {
    func activeTrips(in householdID: String) -> AsyncThrowingStream<[Trip], Error> {
        listen({ self.trips(householdID).whereField("endedAt", isEqualTo: NSNull()) }) { documents in
            documents.compactMap(FirestoreFields.trip)
        }
    }

    func takeCar(carID: String, keyID: String?, by member: Member) async throws -> Trip {
        let householdID = member.householdId
        let carRef = cars(householdID).document(carID)
        let tripRef = trips(householdID).document()
        let keyRef = keyID.map { keys(householdID).document($0) }
        let now = Date()

        return try await transaction { transaction in
            // Reads. If another phone takes this car at the same moment, Firestore notices the car
            // document changed and runs this again; the second run then sees the car is in use.
            let carSnapshot = try transaction.getDocument(carRef)
            guard let car = FirestoreFields.car(carSnapshot, householdID: householdID) else { throw FamKeyError.notFound }

            var activeTrip: Trip?
            var driverName: String?
            if let activeID = FirestoreFields.activeTripID(carSnapshot), let driverID = FirestoreFields.driverID(carSnapshot) {
                activeTrip = Trip(id: activeID, carId: carID, memberId: driverID, startedAt: now, endedAt: nil, keyReturnedTo: nil)
                let driver = try transaction.getDocument(self.members(householdID).document(driverID))
                driverName = FirestoreFields.member(driver, householdID: householdID)?.displayName
            }
            try TripRules.checkCanTake(car: car, activeTrip: activeTrip, member: member, driverName: driverName)

            let keyBelongsToCar = try keyRef.map { FirestoreFields.key(try transaction.getDocument($0))?.carId == carID } ?? false

            // Writes.
            let trip = Trip(id: tripRef.documentID, carId: carID, memberId: member.id, startedAt: now, endedAt: nil, keyReturnedTo: nil)
            transaction.setData(FirestoreFields.newTripData(trip), forDocument: tripRef)
            transaction.updateData(
                ["status": CarStatus.inUse.rawValue, "activeTripId": trip.id, "driverId": member.id],
                forDocument: carRef
            )
            if let keyRef, keyBelongsToCar {
                transaction.updateData(FirestoreFields.holderData(.member(id: member.id)), forDocument: keyRef)
            }
            return trip
        }
    }

    func returnCar(carID: String, by member: Member, keyLeftWith holder: KeyHolder) async throws {
        let householdID = member.householdId
        let carRef = cars(householdID).document(carID)
        let now = Date()

        // A transaction can't search, so find this car's keys first and re-read each one inside it.
        let keyRefs: [DocumentReference]
        do {
            keyRefs = try await keys(householdID).whereField("carId", isEqualTo: carID).getDocuments().documents.map(\.reference)
        } catch {
            throw Self.friendly(error)
        }

        try await transaction { transaction in
            let carSnapshot = try transaction.getDocument(carRef)
            var activeTrip: Trip?
            if let activeID = FirestoreFields.activeTripID(carSnapshot), let driverID = FirestoreFields.driverID(carSnapshot) {
                activeTrip = Trip(id: activeID, carId: carID, memberId: driverID, startedAt: now, endedAt: nil, keyReturnedTo: nil)
            }
            try TripRules.checkCanReturn(activeTrip: activeTrip, member: member)
            guard let trip = activeTrip else { throw FamKeyError.carNotInUse }

            let driverKeys = try keyRefs.filter { ref in
                FirestoreFields.key(try transaction.getDocument(ref))?.holder == .member(id: trip.memberId)
            }
            let description = try self.describe(holder, householdID: householdID, in: transaction)

            transaction.updateData(
                ["endedAt": Timestamp(date: now), "keyReturnedTo": description],
                forDocument: self.trips(householdID).document(trip.id)
            )
            transaction.updateData(
                ["status": CarStatus.available.rawValue, "activeTripId": NSNull(), "driverId": NSNull()],
                forDocument: carRef
            )
            for ref in driverKeys {
                transaction.updateData(FirestoreFields.holderData(holder), forDocument: ref)
            }
        }
    }
}
