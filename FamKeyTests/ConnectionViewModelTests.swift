import Foundation
import Testing
@testable import FamKey

@MainActor
struct ConnectionViewModelTests {
    @Test func onlineShowsNoBanner() {
        let model = ConnectionViewModel(monitor: AlwaysOnlineMonitor())
        model.update(isOnline: true)
        #expect(model.bannerText == nil)
    }

    @Test func goingOfflineRemembersWhenAndComingBackClears() {
        let first = Date(timeIntervalSince1970: 1_000)
        let clock = Clock(time: first)
        let model = ConnectionViewModel(monitor: AlwaysOnlineMonitor(), now: { clock.time })

        model.update(isOnline: false)
        clock.time = first.addingTimeInterval(600)
        model.update(isOnline: false)

        #expect(model.isOffline)
        #expect(model.offlineSince == first)
        #expect(model.bannerText?.hasPrefix("Offline since") == true)

        model.update(isOnline: true)
        #expect(!model.isOffline)
        #expect(model.offlineSince == nil)
        #expect(model.bannerText == nil)
    }
}

private final class Clock: @unchecked Sendable {
    var time: Date
    init(time: Date) { self.time = time }
}
