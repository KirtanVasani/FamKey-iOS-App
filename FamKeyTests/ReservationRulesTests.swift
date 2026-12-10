import Testing
@testable import FamKey

struct ReservationRulesTests {
    @Test func overlappingRangesAreRejected() {
        let existing = [TestData.reservation("a", from: 9, to: 12)]
        let new = TestData.reservation("b", from: 11, to: 13)
        #expect(throws: FamKeyError.reservationOverlaps) {
            try ReservationRules.validate(new, against: existing)
        }
    }

    @Test func rangeInsideAnotherIsRejected() {
        let existing = [TestData.reservation("a", from: 9, to: 18)]
        #expect(throws: FamKeyError.reservationOverlaps) {
            try ReservationRules.validate(TestData.reservation("b", from: 10, to: 11), against: existing)
        }
    }

    @Test func backToBackRangesAreAllowed() throws {
        let existing = [TestData.reservation("a", from: 9, to: 12)]
        try ReservationRules.validate(TestData.reservation("b", from: 12, to: 14), against: existing)
    }

    @Test func otherCarsDoNotConflict() throws {
        let existing = [TestData.reservation("a", car: "other", from: 9, to: 12)]
        try ReservationRules.validate(TestData.reservation("b", from: 10, to: 11), against: existing)
    }

    @Test func editingAReservationDoesNotConflictWithItself() throws {
        let existing = [TestData.reservation("a", from: 9, to: 12)]
        try ReservationRules.validate(TestData.reservation("a", from: 10, to: 13), against: existing)
    }

    @Test func endBeforeStartIsRejected() {
        #expect(throws: FamKeyError.invalidReservationRange) {
            try ReservationRules.validate(TestData.reservation("b", from: 12, to: 12), against: [])
        }
    }
}
