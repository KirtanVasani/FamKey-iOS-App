import Foundation
import Testing
@testable import FamKey

struct KeyGroupBuilderTests {
    private func groups(for member: Member) -> [KeyGroup] {
        let state = DemoData.state(now: TestData.start)
        let summaries = CarSummaryBuilder.build(
            cars: state.cars, keys: state.keys, activeTrips: state.trips,
            members: state.members, currentMemberID: member.id
        )
        return KeyGroupBuilder.build(summaries: summaries, members: state.members, currentMemberID: member.id)
    }

    @Test func hooksComeFirstInPresetOrderThenPeople() {
        let titles = groups(for: DemoData.dad).map(\.title)
        #expect(titles == ["7th floor hook", "10th floor hook", "Mom", "Uncle"])
    }

    @Test func eachKeyAppearsOnce() {
        let all = groups(for: DemoData.dad).flatMap(\.items)
        #expect(all.count == DemoData.state().keys.count)
        #expect(Set(all.map(\.keyID)).count == all.count)
    }

    @Test func spareKeysAreMarked() throws {
        let tenth = try #require(groups(for: DemoData.dad).first { $0.title == "10th floor hook" })
        let citySpare = try #require(tenth.items.first { $0.keyID == "key-city-2" })
        #expect(citySpare.isSpare)
        let seltosMain = try #require(tenth.items.first { $0.keyID == "key-seltos-1" })
        #expect(!seltosMain.isSpare)
    }

    @Test func currentPersonIsCalledYouAndListedFirstAmongPeople() {
        let titles = groups(for: DemoData.mom).map(\.title)
        #expect(titles == ["7th floor hook", "10th floor hook", "You", "Uncle"])
    }
}
