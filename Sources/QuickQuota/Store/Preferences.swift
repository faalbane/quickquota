import Foundation
import Observation

/// What people choose in Settings.
@MainActor @Observable
final class Preferences {
    static let refreshChoices = [5, 10, 30]

    /// All providers in the order the person wants them.
    var order: [Provider] { didSet { defaults.set(order.map(\.rawValue), forKey: Key.order) } }
    var enabled: Set<Provider> { didSet { defaults.set(enabled.map(\.rawValue).sorted(), forKey: Key.enabled) } }
    var refreshMinutes: Int { didSet { defaults.set(refreshMinutes, forKey: Key.refreshMinutes) } }
    var showsPercentInMenuBar: Bool { didSet { defaults.set(showsPercentInMenuBar, forKey: Key.showsPercentInMenuBar) } }
    var tilesInColumn: Bool { didSet { defaults.set(tilesInColumn, forKey: Key.tilesInColumn) } }
    var tilesOverFullScreenApps: Bool { didSet { defaults.set(tilesOverFullScreenApps, forKey: Key.tilesOverFullScreenApps) } }
    var notifies: Bool { didSet { defaults.set(notifies, forKey: Key.notifies) } }
    /// Tools the person picked, for when QuickQuota does not find them or finds the wrong one.
    var chosenTools: [Tool: URL] {
        didSet { Tool.allCases.forEach { defaults.set(chosenTools[$0]?.path, forKey: Key.chosenTool($0)) } }
    }
    var wasWelcomed: Bool { didSet { defaults.set(wasWelcomed, forKey: Key.wasWelcomed) } }

    let defaults: UserDefaults

    /// The providers to show, in order.
    var shown: [Provider] { order.filter(enabled.contains) }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        // Names from an older or a newer version are left out, and providers it did not know go to the end.
        let saved = (defaults.stringArray(forKey: Key.order) ?? []).compactMap(Provider.init)
        order = saved + Provider.allCases.filter { !saved.contains($0) }
        enabled = Set((defaults.stringArray(forKey: Key.enabled) ?? []).compactMap(Provider.init))
        let minutes = defaults.integer(forKey: Key.refreshMinutes)
        refreshMinutes = Self.refreshChoices.contains(minutes) ? minutes : 10
        showsPercentInMenuBar = defaults.object(forKey: Key.showsPercentInMenuBar) as? Bool ?? true
        tilesInColumn = defaults.bool(forKey: Key.tilesInColumn)
        tilesOverFullScreenApps = defaults.object(forKey: Key.tilesOverFullScreenApps) as? Bool ?? true
        notifies = defaults.bool(forKey: Key.notifies)
        chosenTools = Dictionary(uniqueKeysWithValues: Tool.allCases.compactMap { tool in
            defaults.string(forKey: Key.chosenTool(tool)).map { (tool, URL(fileURLWithPath: $0)) }
        })
        wasWelcomed = defaults.bool(forKey: Key.wasWelcomed)
    }

    func setEnabled(_ isEnabled: Bool, _ provider: Provider) {
        if isEnabled { enabled.insert(provider) } else { enabled.remove(provider) }
    }

    /// Moves a provider one place up or down.
    func move(_ provider: Provider, by step: Int) {
        guard let index = order.firstIndex(of: provider), order.indices.contains(index + step) else { return }
        order.swapAt(index, index + step)
    }

    private enum Key {
        static let order = "providers.order"
        static let enabled = "providers.enabled"
        static let refreshMinutes = "refresh.minutes"
        static let showsPercentInMenuBar = "menuBar.showsPercent"
        static let tilesInColumn = "tiles.inColumn"
        static let tilesOverFullScreenApps = "tiles.overFullScreenApps"
        static let notifies = "notifications.on"
        static func chosenTool(_ tool: Tool) -> String { "tool.\(tool.rawValue)" }
        static let wasWelcomed = "welcomed"
    }
}
