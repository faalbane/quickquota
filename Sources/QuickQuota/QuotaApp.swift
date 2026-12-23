import AppKit

/// The running app: what it knows, and the windows that show it.
@MainActor
final class QuotaApp {
    let home: URL
    let preferences: Preferences
    let store: QuotaStore
    let tools: ToolShelf
    let claude: ClaudeLink
    let openRouterKey: OpenRouterKey
    let notifications = Notifications()

    private(set) lazy var card = Card(willShow: store.refreshForViewing) { [unowned self] maxHeight in
        CardView(store: store, preferences: preferences, actions: cardActions, maxHeight: maxHeight)
    }
    private(set) lazy var tiles = Tiles(store: store, preferences: preferences) { [unowned self] in card.toggle(beside: $0) }
    private(set) lazy var settings = HostWindow(title: "QuickQuota Settings") { SettingsView(app: self) }
    private(set) lazy var welcome: HostWindow = HostWindow(title: "Welcome to QuickQuota") {
        Welcome(tools: tools, claude: claude) { [unowned self] in welcome.close() }
    }

    private var statusItem: StatusItem?
    private var claudeWatcher: ClaudeLimitsWatcher?
    private var alerts = LimitAlerts()
    private lazy var heartbeat = Heartbeat(store: store)
    private lazy var menu = QuotaMenu(store: store, preferences: preferences, tiles: tiles, showCard: showCard, settings: openSettings)

    init(home: URL, preferences: Preferences, finder: ToolFinder, connection: ClaudeConnection, keys: any KeyStore, sources: [Provider: any LimitSource]) {
        self.home = home
        self.preferences = preferences
        store = QuotaStore(preferences: preferences, sources: sources)
        tools = ToolShelf(finder: finder, preferences: preferences)
        claude = ClaudeLink(connection)
        openRouterKey = OpenRouterKey(keys)

        store.onChange = { [unowned self] in alert(about: $0) }
        tools.onChoice = { [unowned self] tool in
            Provider.allCases.filter { $0.tool == tool }.forEach { store.refresh($0) }
        }
        claude.onChange = { [unowned self] in
            if claude.state == .connected { preferences.setEnabled(true, .claude) }
            if preferences.wasWelcomed { store.refresh(.claude) }
        }
        openRouterKey.onChange = { [unowned self] isSaved in
            if isSaved { preferences.setEnabled(true, .openrouter) }
            store.refresh(.openrouter)
        }
        notifications.onClick = { [unowned self] in showCard() }
        claudeWatcher = ClaudeLimitsWatcher(connection.files.limits) { [unowned self] news in
            let plan = store.reading(of: .claude).limits?.plan
            store.receive(Limits(windows: news.windows, plan: plan, time: news.time), from: .claude)
        }
    }

    func start() {
        NextUpMenu.installMainMenu(settings: openSettings)
        if preferences.wasWelcomed { begin() } else { showWelcome() }
    }

    /// Somebody opened QuickQuota again, from Finder for example.
    func reopen() {
        if preferences.wasWelcomed { showCard() } else { welcome.show() }
    }

    func showCard() { card.show(beside: gaugeFrame) }

    private func openSettings() { settings.show() }

    private func showWelcome() {
        // Closing the window counts as well, or the app would be running where nobody can see it.
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: welcome.window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.finishWelcome() }
        }
        welcome.show()
    }

    private func finishWelcome() {
        guard !preferences.wasWelcomed else { return }
        preferences.wasWelcomed = true
        Task {
            // Some people are faster than the search for the tools.
            if tools.found == nil { await tools.look() }
            preferences.enabled.formUnion(firstChoice)
            begin()
            // The menu bar takes a moment to make room for the gauge.
            try? await Task.sleep(for: .milliseconds(300))
            showCard()
        }
    }

    /// What the old version showed, or else what is on this Mac.
    private var firstChoice: Set<Provider> {
        let found = Provider.allCases.filter { $0.tool.flatMap { tools.found?[$0] } != nil }
        let choices = [OldVersion.enabledProviders(home: home), Set(found), [.codex, .claude, .antigravity]]
        return choices.first { !$0.isEmpty } ?? []
    }

    private func begin() {
        statusItem = StatusItem(store: store, preferences: preferences, click: { [unowned self] in card.toggle(beside: gaugeFrame) }, menu: menu.make)
        tiles.start()
        heartbeat.start()
    }

    /// The gauge can be missing when the menu bar is full. The card then goes to the corner that it would be near.
    private var gaugeFrame: CGRect {
        let screen = NSScreen.main?.visibleFrame ?? .zero
        return statusItem?.frame ?? CGRect(x: screen.maxX, y: screen.maxY, width: 0, height: 0)
    }

    private var cardActions: CardActions {
        CardActions(
            refresh: store.refreshAll,
            retry: { [unowned self] in store.refresh($0) },
            signIn: { [unowned self] in signIn(with: $0) },
            openSettings: openSettings,
            showMenu: { [unowned self] in
                let corner = NSPoint(x: card.panel.frame.maxX - 32, y: card.panel.frame.maxY - 36)
                menu.makeShort().popUp(positioning: nil, at: corner, in: nil)
            }
        )
    }

    private func signIn(with tool: Tool) {
        Task {
            guard let installed = await tools.finder.find(tool) else { return }
            do { try SignIn.open(tool, installed) } catch { NSAlert(error: error).runModal() }
        }
    }

    private func alert(about provider: Provider) {
        guard preferences.notifies, let windows = store.reading(of: provider).limits?.windows else { return }
        alerts.check(windows, of: provider, now: store.now).forEach(notifications.show)
    }
}
