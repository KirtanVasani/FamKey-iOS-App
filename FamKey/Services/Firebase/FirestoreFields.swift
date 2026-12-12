import FirebaseFirestore
import Foundation

/// Converts between app models and Firestore documents.
/// Field names live here so the stored layout is easy to see in one place.
///
/// Layout:
/// - inviteCodes/{code}:            householdId
/// - households/{id}:               name, inviteCode, createdBy, createdAt, keyPlaces
/// - households/{id}/members/{uid}: displayName, role, photo (small JPEG bytes, optional)
/// - households/{id}/cars/{id}:     name, plate, photoURL, status, activeTripId, driverId, reservationSlots
/// - households/{id}/keys/{id}:     carId, label, holderType ("place" | "member"), holderValue
/// - households/{id}/trips/{id}:    carId, memberId, startedAt, endedAt (null while active), keyReturnedTo
/// - households/{id}/reservations/{id}: carId, memberId, startAt, endAt, note
enum FirestoreFields {

    // MARK: Household and members

    static func household(_ snapshot: DocumentSnapshot) -> Household? {
        guard let data = snapshot.data(),
              let name = data["name"] as? String,
              let inviteCode = data["inviteCode"] as? String else { return nil }
        return Household(id: snapshot.documentID, name: name, inviteCode: inviteCode, keyPlaces: data["keyPlaces"] as? [String] ?? [])
    }

    static func member(_ snapshot: DocumentSnapshot, householdID: String) -> Member? {
        guard let data = snapshot.data(), let name = data["displayName"] as? String else { return nil }
        let role = MemberRole(rawValue: data["role"] as? String ?? "") ?? .member
        return Member(id: snapshot.documentID, householdId: householdID, displayName: name, role: role, photo: data["photo"] as? Data)
    }

    // MARK: Cars

    static func car(_ snapshot: DocumentSnapshot, householdID: String) -> Car? {
        guard let data = snapshot.data(), let name = data["name"] as? String else { return nil }
        return Car(
            id: snapshot.documentID,
            householdId: householdID,
            name: name,
            plate: data["plate"] as? String ?? "",
            photoURL: (data["photoURL"] as? String).flatMap(URL.init(string:)),
            status: CarStatus(rawValue: data["status"] as? String ?? "") ?? .available,
            kind: VehicleKind(rawValue: data["kind"] as? String ?? "") ?? .car,
            make: data["make"] as? String ?? "",
            model: data["model"] as? String ?? "",
            nickname: data["nickname"] as? String ?? ""
        )
    }

    static func newCarData(_ car: Car) -> [String: Any] {
        [
            "name": car.name,
            "plate": car.plate,
            "photoURL": car.photoURL?.absoluteString ?? NSNull(),
            "status": car.status.rawValue,
            "kind": car.kind.rawValue,
            "make": car.make,
            "model": car.model,
            "nickname": car.nickname,
            "activeTripId": NSNull(),
            "driverId": NSNull(),
            "reservationSlots": [String: Any](),
        ]
    }

    static func activeTripID(_ snapshot: DocumentSnapshot) -> String? {
        snapshot.data()?["activeTripId"] as? String
    }

    static func driverID(_ snapshot: DocumentSnapshot) -> String? {
        snapshot.data()?["driverId"] as? String
    }

    // MARK: Keys

    static func key(_ snapshot: DocumentSnapshot) -> CarKey? {
        guard let data = snapshot.data(),
              let carID = data["carId"] as? String,
              let label = data["label"] as? String,
              let holder = holder(from: data) else { return nil }
        return CarKey(id: snapshot.documentID, carId: carID, label: label, holder: holder)
    }

    static func keyData(_ key: CarKey) -> [String: Any] {
        ["carId": key.carId, "label": key.label].merging(holderData(key.holder)) { _, new in new }
    }

    static func holderData(_ holder: KeyHolder) -> [String: Any] {
        switch holder {
        case .place(let name): return ["holderType": "place", "holderValue": name]
        case .member(let id): return ["holderType": "member", "holderValue": id]
        }
    }

    static func holder(from data: [String: Any]) -> KeyHolder? {
        guard let value = data["holderValue"] as? String else { return nil }
        switch data["holderType"] as? String {
        case "place": return .place(value)
        case "member": return .member(id: value)
        default: return nil
        }
    }

    // MARK: Trips

    static func trip(_ snapshot: DocumentSnapshot) -> Trip? {
        guard let data = snapshot.data(),
              let carID = data["carId"] as? String,
              let memberID = data["memberId"] as? String,
              let startedAt = (data["startedAt"] as? Timestamp)?.dateValue() else { return nil }
        return Trip(
            id: snapshot.documentID,
            carId: carID,
            memberId: memberID,
            startedAt: startedAt,
            endedAt: (data["endedAt"] as? Timestamp)?.dateValue(),
            keyReturnedTo: data["keyReturnedTo"] as? String
        )
    }

    static func newTripData(_ trip: Trip) -> [String: Any] {
        [
            "carId": trip.carId,
            "memberId": trip.memberId,
            "startedAt": Timestamp(date: trip.startedAt),
            "endedAt": NSNull(),
            "keyReturnedTo": NSNull(),
        ]
    }

    // MARK: Reservations

    static func reservation(_ snapshot: DocumentSnapshot) -> Reservation? {
        guard let data = snapshot.data(),
              let carID = data["carId"] as? String,
              let memberID = data["memberId"] as? String,
              let startAt = (data["startAt"] as? Timestamp)?.dateValue(),
              let endAt = (data["endAt"] as? Timestamp)?.dateValue() else { return nil }
        return Reservation(id: snapshot.documentID, carId: carID, memberId: memberID, startAt: startAt, endAt: endAt, note: data["note"] as? String ?? "")
    }

    static func reservationData(_ reservation: Reservation) -> [String: Any] {
        [
            "carId": reservation.carId,
            "memberId": reservation.memberId,
            "startAt": Timestamp(date: reservation.startAt),
            "endAt": Timestamp(date: reservation.endAt),
            "note": reservation.note,
        ]
    }

    /// The car document keeps a small copy of each reservation's time range ("slots") so the
    /// double-booking check can run inside a transaction, which can't search other documents.
    static func reservationSlots(_ snapshot: DocumentSnapshot) -> [Reservation] {
        guard let slots = snapshot.data()?["reservationSlots"] as? [String: Any] else { return [] }
        return slots.compactMap { id, value in
            guard let slot = value as? [String: Any],
                  let start = (slot["startAt"] as? Timestamp)?.dateValue(),
                  let end = (slot["endAt"] as? Timestamp)?.dateValue() else { return nil }
            return Reservation(id: id, carId: snapshot.documentID, memberId: slot["memberId"] as? String ?? "", startAt: start, endAt: end, note: "")
        }
    }

    static func slotData(_ reservation: Reservation) -> [String: Any] {
        ["startAt": Timestamp(date: reservation.startAt), "endAt": Timestamp(date: reservation.endAt), "memberId": reservation.memberId]
    }
}
