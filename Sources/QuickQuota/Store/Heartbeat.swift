import AppKit

/// Calls the store once a minute, but not while the display sleeps.
@MainActor
final class Heartbeat {
    /// The network needs a moment after waking.
    private static let pauseAfterWaking: Duration = .seconds(10)

    private let store: QuotaStore
    private var timer: Timer?
    private var waking: Task<Void, Never>?

    init(store: QuotaStore) {
        self.store = store
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(stop), name: NSWorkspace.screensDidSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(wakeUp), name: NSWorkspace.screensDidWakeNotification, object: nil)
    }

    /// Asks everyone now, and regularly from here on.
    func start() {
        stop()
        store.refreshAll()
        let timer = Timer(timeInterval: 60, repeats: true) { [store] _ in
            MainActor.assumeIsolated { store.tick() }
        }
        timer.tolerance = 10
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    @objc private func stop() {
        timer?.invalidate()
        waking?.cancel()
    }

    @objc private func wakeUp() {
        waking?.cancel()
        store.catchUp()
        waking = Task {
            guard (try? await Task.sleep(for: Self.pauseAfterWaking)) != nil else { return }
            start()
        }
    }
}
