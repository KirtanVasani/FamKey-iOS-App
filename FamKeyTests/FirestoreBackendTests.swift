import FirebaseCore
import FirebaseFirestore
import Foundation
import Testing
@testable import FamKey

/// Runs against the Firebase Local Emulator (real Firestore transactions and security rules).
/// Skipped unless the test run has FAMKEY_EMULATOR=1, e.g.:
///   firebase emulators:exec --only auth,firestore \
///     "TEST_RUNNER_FAMKEY_EMULATOR=1 xcodebuild test -scheme FamKey -destination 'platform=iOS Simulator,name=iPhone 17'"
enum Emulator {
    static var isEnabled: Bool { ProcessInfo.processInfo.environment["FAMKEY_EMULATOR"] == "1" }

    /// Each call is a separate Firebase app, so it signs in as a different person.
    static func person() throws -> FirestoreBackend {
        let name = "test" + UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let app = try #require(FirebaseSetup.configureEmulator(name: name))
        return FirestoreBackend(app: app)
    }

    static func first<T>(_ stream: AsyncThrowingStream<T, Error>) async throws -> T? {
        for try await value in stream { return value }
        return nil
    }

    /// Reads straight from the server. A listener's first answer can come from the local cache,
    /// which is fine in the app (the server answer follows) but not for checking what was saved.
    static func server(_ query: Query) async throws -> [QueryDocumentSnapshot] {
        try await query.getDocuments(source: .server).documents
    }
}

@Suite(.enabled(if: Emulator.isEnabled), .serialized)
struct FirestoreBackendTests {
    /// An admin with a family, one car with keys on two hooks, and a second member who joined.
    struct Family {
        let admin: FirestoreBackend
        let adminMember: Member
        let other: FirestoreBackend
        let otherMember: Member
        let household: Household
        let car: Car
    }

    private func makeFamily() async throws -> Family {
        let admin = try Emulator.person()
        let (household, adminMember) = try await admin.createHousehold(name: "Test Family", adminName: "Dad")
        let car = Car(id: UUID().uuidString, householdId: household.id, name: "Honda City", plate: "GJ 01", photoURL: nil, status: .available)
        try await admin.addCar(car, keys: [
            CarKey(id: "\(car.id)-main", carId: car.id, label: "Main key", holder: .place("7th floor hook")),
            CarKey(id: "\(car.id)-spare", carId: car.id, label: "Spare key", holder: .place("10th floor hook")),
        ])
        let other = try Emulator.person()
        let (_, otherMember) = try await other.joinHousehold(inviteCode: household.inviteCode.lowercased(), displayName: "Mom")
        return Family(admin: admin, adminMember: adminMember, other: other, otherMember: otherMember, household: household, car: car)
    }

    @Test func createAndJoinShareMembers() async throws {
        let family = try await makeFamily()
        #expect(family.adminMember.role == .admin)
        #expect(family.otherMember.role == .member)
        let members = try await Emulator.server(family.other.members(family.household.id))
            .compactMap { FirestoreFields.member($0, householdID: family.household.id) }
        #expect(Set(members.map(\.displayName)) == ["Dad", "Mom"])
    }

    @Test func wrongInviteCodeIsRejected() async throws {
        let person = try Emulator.person()
        await #expect(throws: FamKeyError.householdNotFound) {
            _ = try await person.joinHousehold(inviteCode: "ZZZZZZ", displayName: "X")
        }
    }

    @Test func onlyOneOfTwoSimultaneousTakesSucceeds() async throws {
        let family = try await makeFamily()
        async let first: Result<Trip, Error> = Result { try await family.admin.takeCar(carID: family.car.id, keyID: nil, by: family.adminMember) }
        async let second: Result<Trip, Error> = Result { try await family.other.takeCar(carID: family.car.id, keyID: nil, by: family.otherMember) }
        let results = await [first, second]

        let successes = results.filter { if case .success = $0 { return true } else { return false } }
        #expect(successes.count == 1)
        let failure = results.compactMap { result -> FamKeyError? in
            if case .failure(let error) = result { return error as? FamKeyError }
            return nil
        }.first
        #expect(failure == .carAlreadyInUse(by: "Dad") || failure == .carAlreadyInUse(by: "Mom"))

        let active = try await Emulator.first(family.admin.activeTrips(in: family.household.id))
        #expect(active?.filter { $0.carId == family.car.id }.count == 1)
    }

    @Test func takeThenReturnMovesKeyAndFreesCar() async throws {
        let family = try await makeFamily()
        _ = try await family.other.takeCar(carID: family.car.id, keyID: "\(family.car.id)-main", by: family.otherMember)

        var keys = try await Emulator.server(family.admin.keys(family.household.id)).compactMap(FirestoreFields.key)
        #expect(keys.first { $0.id == "\(family.car.id)-main" }?.holder == .member(id: family.otherMember.id))

        try await family.other.returnCar(carID: family.car.id, by: family.otherMember, keyLeftWith: .place("10th floor hook"))

        keys = try await Emulator.server(family.admin.keys(family.household.id)).compactMap(FirestoreFields.key)
        #expect(keys.first { $0.id == "\(family.car.id)-main" }?.holder == .place("10th floor hook"))
        let cars = try await Emulator.server(family.admin.cars(family.household.id))
            .compactMap { FirestoreFields.car($0, householdID: family.household.id) }
        #expect(cars.first?.status == .available)
        let active = try await Emulator.server(family.admin.trips(family.household.id).whereField("endedAt", isEqualTo: NSNull()))
        #expect(active.isEmpty)
    }

    @Test func memberCannotReturnSomeoneElsesTrip() async throws {
        let family = try await makeFamily()
        _ = try await family.admin.takeCar(carID: family.car.id, keyID: nil, by: family.adminMember)
        await #expect(throws: FamKeyError.notYourTrip) {
            try await family.other.returnCar(carID: family.car.id, by: family.otherMember, keyLeftWith: .place("7th floor hook"))
        }
    }

    @Test func handingOffWhileDrivingEndsTrip() async throws {
        let family = try await makeFamily()
        _ = try await family.other.takeCar(carID: family.car.id, keyID: "\(family.car.id)-main", by: family.otherMember)
        try await family.other.handOff(keyID: "\(family.car.id)-main", to: .member(id: family.adminMember.id), by: family.otherMember)

        let keys = try await Emulator.server(family.admin.keys(family.household.id)).compactMap(FirestoreFields.key)
        #expect(keys.first { $0.id == "\(family.car.id)-main" }?.holder == .member(id: family.adminMember.id))
        let active = try await Emulator.server(family.admin.trips(family.household.id).whereField("endedAt", isEqualTo: NSNull()))
        #expect(active.isEmpty)
    }

    @Test func memberCannotTakeKeyFromSomeone() async throws {
        let family = try await makeFamily()
        try await family.admin.handOff(keyID: "\(family.car.id)-main", to: .member(id: family.adminMember.id), by: family.adminMember)
        await #expect(throws: FamKeyError.keyNotHeldByYou) {
            try await family.other.handOff(keyID: "\(family.car.id)-main", to: .member(id: family.otherMember.id), by: family.otherMember)
        }
    }

    @Test func overlappingReservationIsRejected() async throws {
        let family = try await makeFamily()
        let start = Date().addingTimeInterval(3600)
        func reservation(_ id: String, from: Double, to: Double, member: Member) -> Reservation {
            Reservation(id: id, carId: family.car.id, memberId: member.id,
                        startAt: start.addingTimeInterval(from * 3600), endAt: start.addingTimeInterval(to * 3600), note: "")
        }
        try await family.admin.reserve(reservation(UUID().uuidString, from: 0, to: 3, member: family.adminMember), in: family.household.id)
        await #expect(throws: FamKeyError.reservationOverlaps) {
            try await family.other.reserve(reservation(UUID().uuidString, from: 2, to: 4, member: family.otherMember), in: family.household.id)
        }
        try await family.other.reserve(reservation(UUID().uuidString, from: 3, to: 4, member: family.otherMember), in: family.household.id)
    }

    // MARK: Account deletion

    @Test func deletingAccountRemovesMembershipAndBookings() async throws {
        let family = try await makeFamily()
        let start = Date().addingTimeInterval(3600)
        try await family.other.reserve(Reservation(
            id: UUID().uuidString, carId: family.car.id, memberId: family.otherMember.id,
            startAt: start, endAt: start.addingTimeInterval(3600), note: ""
        ), in: family.household.id)

        try await family.other.deleteAccount(member: family.otherMember, verification: nil)

        let members = try await Emulator.server(family.admin.members(family.household.id))
        #expect(members.map(\.documentID) == [family.adminMember.id])
        let bookings = try await Emulator.server(family.admin.reservations(family.household.id))
        #expect(bookings.isEmpty)
        #expect(family.other.auth.currentUser == nil)
    }

    @Test func deletingAccountIsBlockedWhileDriving() async throws {
        let family = try await makeFamily()
        _ = try await family.other.takeCar(carID: family.car.id, keyID: nil, by: family.otherMember)
        await #expect(throws: FamKeyError.returnCarBeforeDeleting) {
            try await family.other.deleteAccount(member: family.otherMember, verification: nil)
        }
    }

    @Test func lastMemberDeletingRemovesTheFamily() async throws {
        let admin = try Emulator.person()
        let (household, member) = try await admin.createHousehold(name: "Solo", adminName: "Me")
        let car = Car(id: UUID().uuidString, householdId: household.id, name: "Swift", plate: "", photoURL: nil, status: .available)
        try await admin.addCar(car, keys: [CarKey(id: "\(car.id)-main", carId: car.id, label: "Main key", holder: .place("Hook"))])

        try await admin.deleteAccount(member: member, verification: nil)

        // Look with a fresh person: the family and its invite code are gone.
        let outsider = try Emulator.person()
        await #expect(throws: FamKeyError.householdNotFound) {
            _ = try await outsider.joinHousehold(inviteCode: household.inviteCode, displayName: "X")
        }
    }

    // MARK: Security rules

    @Test func membersCannotAddCars() async throws {
        let family = try await makeFamily()
        let car = Car(id: UUID().uuidString, householdId: family.household.id, name: "X", plate: "", photoURL: nil, status: .available)
        await #expect(throws: FamKeyError.noAccess) {
            try await family.other.addCar(car, keys: [])
        }
    }

    @Test func outsidersCannotReadAFamily() async throws {
        let family = try await makeFamily()
        let outsider = try Emulator.person()
        await #expect(throws: FamKeyError.noAccess) {
            _ = try await Emulator.first(outsider.cars(in: family.household.id))
        }
    }

    @Test func membersCannotMakeThemselvesAdmin() async throws {
        let family = try await makeFamily()
        // updateMember only ever sends the name, so write the role directly to check the rule blocks it.
        await #expect(throws: (any Error).self) {
            try await family.other.members(family.household.id).document(family.otherMember.id).updateData(["role": "admin"])
        }
    }

    @Test func lastAdminLeavingPromotesSomeone() async throws {
        let family = try await makeFamily()
        try await family.admin.leaveHousehold(member: family.adminMember)
        let members = try await Emulator.server(family.other.members(family.household.id))
            .compactMap { FirestoreFields.member($0, householdID: family.household.id) }
        #expect(members.count == 1)
        #expect(members.first?.role == .admin)
    }
}

private extension Result where Failure == Error {
    init(catching body: () async throws -> Success) async {
        do { self = .success(try await body()) } catch { self = .failure(error) }
    }
}
