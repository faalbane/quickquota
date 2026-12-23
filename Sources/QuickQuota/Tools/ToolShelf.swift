import Foundation
import Observation

/// Which tools are on this Mac, for Settings and the welcome window.
@MainActor @Observable
final class ToolShelf {
    /// Nil while still looking.
    private(set) var found: [Tool: URL]?
    @ObservationIgnored var onChoice: (Tool) -> Void = { _ in }

    let finder: ToolFinder
    private let preferences: Preferences

    init(finder: ToolFinder, preferences: Preferences) {
        self.finder = finder
        self.preferences = preferences
    }

    func look() async {
        var found: [Tool: URL] = [:]
        for tool in Tool.allCases { found[tool] = await finder.find(tool)?.url }
        self.found = found
    }

    func choose(_ url: URL?, for tool: Tool) async {
        preferences.chosenTools[tool] = url
        await finder.choose(url, for: tool)
        onChoice(tool)
        await look()
    }
}
