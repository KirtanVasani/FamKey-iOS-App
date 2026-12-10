import Testing
@testable import FamKey

struct KeyRulesTests {
    let mom = DemoData.mom
    let aunt = DemoData.aunt
    let admin = DemoData.dad

    @Test func anyoneCanPickUpAKeyFromAHook() {
        let key = CarKey(id: "k", carId: "c", label: "Main", holder: .place("7th floor hook"))
        #expect(KeyRules.canHandOff(key, by: aunt))
    }

    @Test func holderCanHandOffTheirKey() {
        let key = CarKey(id: "k", carId: "c", label: "Main", holder: .member(id: mom.id))
        #expect(KeyRules.canHandOff(key, by: mom))
    }

    @Test func othersCannotTakeAKeyFromSomeone() {
        let key = CarKey(id: "k", carId: "c", label: "Main", holder: .member(id: mom.id))
        #expect(!KeyRules.canHandOff(key, by: aunt))
        #expect(throws: FamKeyError.keyNotHeldByYou) {
            try KeyRules.checkCanHandOff(key, by: aunt, to: .member(id: aunt.id))
        }
    }

    @Test func adminCanMoveAnyKey() {
        let key = CarKey(id: "k", carId: "c", label: "Main", holder: .member(id: mom.id))
        #expect(KeyRules.canHandOff(key, by: admin))
    }

    @Test func movingToSameHolderIsRejected() {
        let key = CarKey(id: "k", carId: "c", label: "Main", holder: .place("7th floor hook"))
        #expect(throws: FamKeyError.keyAlreadyThere) {
            try KeyRules.checkCanHandOff(key, by: mom, to: .place("7th floor hook"))
        }
    }
}
