import Testing
@testable import FamKey

struct CarSummaryBuilderTests {
    let state = DemoData.state(now: TestData.start)

    private func summaries(for member: Member = DemoData.dad) -> [CarSummary] {
        CarSummaryBuilder.build(cars: state.cars, keys: state.keys, activeTrips: state.trips, members: state.members, currentMemberID: member.id)
    }

    @Test func sortsCarsByName() {
        #expect(summaries().map(\.car.name) == ["Honda City", "Hyundai Creta", "Kia Seltos", "Maruti Swift", "Toyota Fortuner"])
    }

    @Test func carWithActiveTripIsInUseByDriver() throws {
        let fortuner = try #require(summaries().first { $0.id == "car-fortuner" })
        #expect(fortuner.status == .inUse)
        #expect(fortuner.driver?.displayName == "Mom")
        #expect(fortuner.action(for: DemoData.dad.id) == .unavailable("In use by Mom"))
        #expect(fortuner.action(for: DemoData.mom.id) == .giveBack)
    }

    @Test func staleInUseStatusWithoutTripShowsAvailable() {
        let car = Car(id: "x", householdId: "h", name: "X", plate: "", photoURL: nil, status: .inUse)
        #expect(CarSummaryBuilder.status(for: car, activeTrip: nil) == .available)
    }

    @Test func keyLocationTextGroupsSamePlace() throws {
        let seltos = try #require(summaries().first { $0.id == "car-seltos" })
        #expect(seltos.keyLocationText == "10th floor hook (2)")
        let fortuner = try #require(summaries().first { $0.id == "car-fortuner" })
        #expect(fortuner.keyLocationText == "With Mom · 10th floor hook")
    }

    @Test func keyHeldByCurrentPersonReadsWithYou() throws {
        let fortuner = try #require(summaries(for: DemoData.mom).first { $0.id == "car-fortuner" })
        #expect(fortuner.keys.contains { $0.holderName == "With you" })
    }

    @Test func inServiceCarCannotBeTaken() throws {
        let creta = try #require(summaries().first { $0.id == "car-creta" })
        #expect(creta.action(for: DemoData.dad.id) == .unavailable("In service"))
    }
}
