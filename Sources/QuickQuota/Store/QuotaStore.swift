import Foundation
import Observation

/// Knows what every provider said last, and decides when to ask again.
@MainActor @Observable
final class QuotaStore {
    /// What is known about one provider.
    private struct Knowledge {
        var limits: Limits?
        var problem: Problem?
        var asked = Date.distantPast

        mutating func succeed(_ limits: Limits) {
            self.limits = limits
            problem = nil
        }

        mutating func fail(_ problem: Problem) {
            self.problem = problem
            switch problem {
            // The numbers belong to an account or a connection that is gone.
            case .signedOut, .notInstalled, .notConnected: limits = nil
            case .failed, .waiting: break
            }
        }
    }

    /// Numbers this young are not asked for again just because somebody looks at them.
    private static let young: TimeInterval = 60
    /// How late a refresh may be before its numbers count as old.
    private static let slack: TimeInterval = 5 * 60

    /// The moment that all readings are for. Moves on once a minute.
    private(set) var now: Date
    private(set) var refreshing: Set<Provider> = []
    private var knowledge: [Provider: Knowledge] = [:]
    private var askAgain: Set<Provider> = []

    private let preferences: Preferences
    private let sources: [Provider: any LimitSource]
    private let clock: () -> Date
    /// Called with every new reading, and with all of them when time has passed.
    @ObservationIgnored var onChange: (Provider) -> Void = { _ in }

    init(preferences: Preferences, sources: [Provider: any LimitSource], clock: @escaping () -> Date = Date.init) {
        self.preferences = preferences
        self.sources = sources
        self.clock = clock
        now = clock()
    }

    func reading(of provider: Provider) -> Reading {
        let known = knowledge[provider]
        return Reading(limits: known?.limits, problem: known?.problem, now: now, freshFor: interval + Self.slack)
    }

    /// The lowest percentage of all, and whether it is an old one.
    var lowest: (percentLeft: Double, isStale: Bool)? {
        preferences.shown.map(reading)
            .compactMap { reading in reading.limits?.tightest.map { (percentLeft: $0.percentLeft, isStale: reading.isStale) } }
            .min { $0.percentLeft < $1.percentLeft }
    }

    /// Asks one provider. When it is being asked already it is asked once more after that, because what the
    /// person has just changed may not be in the first answer.
    func refresh(_ provider: Provider) {
        guard let source = sources[provider] else { return }
        guard refreshing.insert(provider).inserted else {
            askAgain.insert(provider)
            return
        }
        Task {
            repeat {
                askAgain.remove(provider)
                await ask(source, about: provider)
            } while askAgain.contains(provider)
            refreshing.remove(provider)
        }
    }

    func refreshAll() { preferences.shown.forEach(refresh) }

    /// Takes in numbers that nobody had to ask for.
    func receive(_ limits: Limits, from provider: Provider) {
        guard preferences.enabled.contains(provider) else { return }
        knowledge[provider, default: Knowledge()].succeed(limits)
        now = clock()
        onChange(provider)
    }

    /// Moves the clock on: the numbers get older, and limits whose reset time has passed are full.
    func catchUp() {
        now = clock()
        preferences.shown.forEach(onChange)
    }

    /// Somebody wants to see the numbers: asks for those that are missing or not from this minute.
    func refreshForViewing() {
        catchUp()
        refreshThose { $0.problem != nil || now.timeIntervalSince($0.asked) > Self.young }
    }

    /// Once a minute: asks the providers whose turn it is.
    func tick() {
        catchUp()
        refreshThose { now.timeIntervalSince($0.asked) >= interval }
    }

    private var interval: TimeInterval { TimeInterval(preferences.refreshMinutes * 60) }

    private func refreshThose(where isDue: (Knowledge) -> Bool) {
        for provider in preferences.shown where !refreshing.contains(provider) && isDue(knowledge[provider] ?? Knowledge()) {
            refresh(provider)
        }
    }

    private func ask(_ source: any LimitSource, about provider: Provider) async {
        knowledge[provider, default: Knowledge()].asked = clock()
        do {
            let limits = try await source.limits()
            knowledge[provider]?.succeed(limits)
        } catch {
            knowledge[provider]?.fail(error)
        }
        now = clock()
        onChange(provider)
    }
}
