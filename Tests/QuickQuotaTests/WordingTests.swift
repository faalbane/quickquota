import Foundation
import Testing
@testable import QuickQuota

struct WordingTests {
    private let british = Wording(locale: Locale(identifier: "en_GB"), timeZone: .gmt)
    private let american = Wording(locale: Locale(identifier: "en_US"), timeZone: .gmt)

    @Test(arguments: [
        (-5, "1 min"), (0, "1 min"), (61, "2 min"), (2700, "45 min"), (3600, "1 h"), (7800, "2 h 10 min"), (86_400, "1 d"), (274_200, "3 d 4 h"),
    ] as [(Double, String)])
    func durations(seconds: Double, text: String) {
        #expect(Wording.duration(seconds) == text)
    }

    @Test func timesHaveADayOnlyWhenItIsNotToday() {
        #expect(british.moment(.noonish, now: .noonish) == "14:05")
        #expect(british.moment(.noonish - 86_400, now: .noonish) == "Tue 14:05")
        #expect(british.moment(.noonish + 11 * 86_400, now: .noonish) == "3 Jan 14:05")
        #expect(american.moment(.noonish, now: .noonish).hasPrefix("2:05"))
        #expect(british.when(.noonish + 155 * 60, now: .noonish) == "at 16:40")
        #expect(british.when(.noonish + 86_400, now: .noonish) == "Thu at 14:05")
        #expect(british.countdown(to: .noonish + 130 * 60, now: .noonish) == "resets in 2 h 10 min")
    }

    @Test func agesSayHowOldTheNumbersAre() {
        func age(_ reading: (Limits) -> Reading, secondsAgo: Double) -> String? {
            british.age(of: reading(Limits(windows: [], time: .noonish - secondsAgo)), now: .noonish)
        }
        #expect(age(Reading.live, secondsAgo: 20) == "just now")
        #expect(age(Reading.live, secondsAgo: 250) == "4 min ago")
        #expect(age({ .stale($0, reason: nil) }, secondsAgo: 3600) == "as of 13:05")
        #expect(british.age(of: .missing(.signedOut), now: .noonish) == nil)
    }

    @Test func summariesForTheMenu() {
        let windows = [LimitWindow(name: "5 hours", percentLeft: 82), LimitWindow(name: "Week", percentLeft: 40.4, resetsAt: .noonish + 3600)]
        let limits = Limits(windows: windows, time: .noonish)
        #expect(Reading.live(limits).summary(now: .noonish) == "40% left, resets in 1 h, updated just now")
        #expect(Reading.stale(limits, reason: nil).summary(now: .noonish).hasPrefix("40% left, resets in 1 h, as of "))
        #expect(Reading.live(Limits(windows: [], time: .noonish)).summary(now: .noonish + 250) == "no limit, updated 4 min ago")
        #expect(Reading.missing(.signedOut).summary(now: .noonish) == "not signed in")
    }

    @Test(arguments: [(100, .calm), (30, .calm), (29.6, .calm), (29.4, .low), (10, .low), (9.4, .critical), (0, .critical)] as [(Double, Level)])
    func colours(percent: Double, level: Level) {
        #expect(Level(percentLeft: percent) == level)
    }

    @Test(arguments: [(nil, 50), (0, 0), (8, 0), (25, 33), (44, 50), (64, 67), (90, 100)] as [(Double?, Int)])
    func theNeedlePointsToWhatIsLeft(percent: Double?, step: Int) {
        #expect(Gauge.symbol(percentLeft: percent) == "gauge.with.dots.needle.\(step)percent")
    }
}
