import Foundation
import Testing
@testable import QuickQuota

struct LimitAlertsTests {
    private var alerts = LimitAlerts()
    private let wording = Wording(locale: Locale(identifier: "en_GB"), timeZone: .gmt)

    private mutating func titles(_ provider: Provider = .codex, _ percents: Double..., now: Date = .noonish) -> [String] {
        let windows = percents.enumerated().map { index, percent in
            LimitWindow(name: index == 0 ? "5 hours" : "Week", percentLeft: percent, resetsAt: Date(timeIntervalSince1970: 1_798_044_000))
        }
        return alerts.check(windows, of: provider, now: now, wording: wording).map(\.title)
    }

    @Test mutating func aLowLimitIsSaidOnce() {
        #expect(titles(.codex, 11).isEmpty)
        #expect(titles(.codex, 10) == ["Codex: 10% left, resets at 16:40"])
        #expect(titles(.codex, 9).isEmpty)
        #expect(titles(.codex, 0).isEmpty)
    }

    @Test mutating func lowIsSaidAgainOnceThereWasPlenty() {
        _ = titles(.codex, 10)
        #expect(titles(.codex, 15).isEmpty)
        #expect(titles(.codex, 9).isEmpty, "it only went back and forth")
        #expect(titles(.codex, 98).isEmpty)
        #expect(titles(.codex, 3).count == 1)
    }

    @Test mutating func fullAgainIsSaidOnlyAfterItWasLow() {
        #expect(titles(.claude, 100).isEmpty)
        _ = titles(.claude, 4)
        #expect(titles(.claude, 12).isEmpty)
        #expect(titles(.claude, 100) == ["Claude is back to full"])
        #expect(titles(.claude, 100).isEmpty)
        #expect(titles(.claude, 3).count == 1, "the next time counts again")
    }

    @Test mutating func fullIsNoGoodNewsWhileAnotherLimitIsLow() {
        _ = titles(.claude, 4, 50)
        #expect(titles(.claude, 100, 8) == ["Claude: 8% left, resets at 16:40"])
        #expect(titles(.claude, 100, 100) == ["Claude is back to full"])
    }

    @Test mutating func providersDoNotGetInEachOthersWay() {
        _ = titles(.claude, 4)
        _ = titles(.codex, 4)
        #expect(titles(.codex, 100) == ["Codex is back to full"])
    }

    @Test mutating func saysWhichLimitItIs() {
        let window = LimitWindow(group: "Gemini models", name: "Week", percentLeft: 2)
        #expect(alerts.check([window], of: .antigravity, now: .noonish) == [LimitAlert(title: "Antigravity: 2% left", text: "Gemini models, Week")])
    }
}
