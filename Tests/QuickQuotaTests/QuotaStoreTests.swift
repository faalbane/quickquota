import Foundation
import Testing
@testable import QuickQuota

/// Says what the test wants, when the test wants it.
private actor FakeSource: LimitSource {
    private(set) var asked = 0
    private var answer: Result<Limits, Problem>
    private var isHeld = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    init(_ answer: Result<Limits, Problem>) { self.answer = answer }

    func limits() async throws(Problem) -> Limits {
        asked += 1
        let answer = answer
        if isHeld { await withCheckedContinuation { waiting.append($0) } }
        return try answer.get()
    }

    func say(_ answer: Result<Limits, Problem>) { self.answer = answer }

    func hold() { isHeld = true }

    func letGo() {
        isHeld = false
        waiting.forEach { $0.resume() }
        waiting = []
    }
}

private func limits(_ percent: Double, minutesAgo: Double = 0, resetsIn minutes: Double? = nil) -> Result<Limits, Problem> {
    let window = LimitWindow(name: "Week", percentLeft: percent, resetsAt: minutes.map { .noonish + $0 * 60 })
    return .success(Limits(windows: [window], time: .noonish - minutesAgo * 60))
}

@MainActor
struct QuotaStoreTests {
    private final class Clock { var now = Date.noonish }

    private let clock = Clock()
    private let preferences = Preferences(defaults: MemoryDefaults())
    private let codex = FakeSource(limits(80))
    private let router = FakeSource(limits(40))
    private let store: QuotaStore

    init() {
        preferences.enabled = [.codex, .openrouter]
        store = QuotaStore(preferences: preferences, sources: [.codex: codex, .openrouter: router], clock: { [clock] in clock.now })
    }

    /// Waits until everyone has answered.
    private func settle() async { #expect(await eventually { store.refreshing.isEmpty }) }

    @Test func nothingIsLiveBeforeAnyoneHasAnswered() async throws {
        #expect(store.reading(of: .codex) == .missing(.waiting("Asking for your limits…")))
        #expect(store.lowest == nil)
        store.refreshAll()
        await settle()
        #expect(try store.reading(of: .codex) == .live(limits(80).get()))
        #expect(store.lowest?.percentLeft == 40)
    }

    @Test func oneQuestionAtATimeAndOneMoreWhenSomethingChangedMeanwhile() async throws {
        await codex.hold()
        store.refresh(.codex)
        #expect(await eventually { await codex.asked == 1 })
        for _ in 0..<3 { store.refresh(.codex) }
        #expect(store.refreshing == [.codex])
        await codex.say(limits(70))
        await codex.letGo()
        await settle()
        #expect(await codex.asked == 2)
        #expect(try store.reading(of: .codex) == .live(limits(70).get()))
    }

    @Test func numbersGetOldByTheirOwnTime() async throws {
        await codex.say(limits(80, minutesAgo: 14))
        store.refresh(.codex)
        await settle()
        #expect(!store.reading(of: .codex).isStale)
        clock.now += 120
        store.tick()
        #expect(store.reading(of: .codex).isStale)
        #expect(store.lowest?.isStale == true)
        // Asking again does not make the same numbers any newer.
        await settle()
        store.refresh(.codex)
        await settle()
        #expect(store.reading(of: .codex).isStale)
    }

    @Test func aFailureKeepsTheNumbersButNotAsLive() async throws {
        store.refresh(.codex)
        await settle()
        await codex.say(.failure(.failed("No network.")))
        store.refresh(.codex)
        await settle()
        #expect(try store.reading(of: .codex) == .stale(limits(80).get(), reason: "No network."))
        await codex.say(.failure(.signedOut))
        store.refresh(.codex)
        await settle()
        #expect(store.reading(of: .codex) == .missing(.signedOut))
        // The numbers of an account that is gone do not come back with the next failure.
        await codex.say(.failure(.failed("No network.")))
        store.refresh(.codex)
        await settle()
        #expect(store.reading(of: .codex) == .missing(.failed("No network.")))
    }

    @Test func aLimitIsFullAgainWhenItsTimeHasCome() async throws {
        await codex.say(limits(5, resetsIn: 10))
        store.refresh(.codex)
        await settle()
        #expect(store.lowest?.percentLeft == 5)
        clock.now += 10 * 60
        await codex.say(.failure(.failed("No network.")))
        store.tick()
        #expect(store.lowest?.percentLeft == 100)
    }

    @Test func everyoneHasTheirTurnWhenTheIntervalIsOver() async throws {
        store.refreshAll()
        await settle()
        clock.now += 9 * 60
        store.tick()
        await settle()
        #expect(await codex.asked == 1)
        clock.now += 60
        store.tick()
        await settle()
        #expect(await codex.asked == 2)
        #expect(await router.asked == 2)
        preferences.refreshMinutes = 5
        clock.now += 5 * 60
        store.tick()
        await settle()
        #expect(await codex.asked == 3)
    }

    @Test func lookingAsksOnlyForWhatIsMissingOrOld() async throws {
        await router.say(.failure(.notConnected))
        store.refreshAll()
        await settle()
        clock.now += 30
        store.refreshForViewing()
        await settle()
        #expect(await codex.asked == 1)
        #expect(await router.asked == 2)
        clock.now += 31
        store.refreshForViewing()
        await settle()
        #expect(await codex.asked == 2)
    }

    @Test func lookingMovesTheClockOn() async throws {
        await codex.say(limits(5, resetsIn: 10))
        store.refresh(.codex)
        await settle()
        await codex.hold()
        clock.now += 11 * 60
        store.refreshForViewing()
        #expect(store.lowest?.percentLeft == 100, "before anyone has answered")
        await codex.letGo()
        await settle()
    }

    @Test func aProviderThatIsOffIsNotAsked() async throws {
        preferences.setEnabled(false, .codex)
        store.refreshAll()
        await settle()
        store.receive(try limits(3).get(), from: .codex)
        #expect(await codex.asked == 0)
        #expect(store.lowest?.percentLeft == 40)
    }

    @Test func numbersThatComeInByThemselvesCount() async throws {
        await codex.say(.failure(.waiting("Soon.")))
        store.refresh(.codex)
        await settle()
        #expect(store.reading(of: .codex) == .missing(.waiting("Soon.")))
        var changed: [Provider] = []
        store.onChange = { changed.append($0) }
        store.receive(try limits(30).get(), from: .codex)
        #expect(store.lowest?.percentLeft == 30)
        #expect(changed == [.codex])
    }
}
