import AppKit
import SwiftUI

/// Which providers are shown, in which order, and where their tools are.
struct ProviderSettings: View {
    let preferences: Preferences
    let tools: ToolShelf
    let home: URL

    var body: some View {
        Section("Providers") {
            ForEach(preferences.order) { provider in
                HStack(spacing: 10) {
                    Image(systemName: provider.symbol).frame(width: 20).foregroundStyle(Color.softText).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(provider.name)
                        Text(place(of: provider)).font(.caption).foregroundStyle(Color.softText).lineLimit(1).truncationMode(.middle).help(place(of: provider))
                    }
                    Spacer()
                    if let tool = provider.tool { toolButtons(tool, for: provider) }
                    orderButtons(for: provider)
                    Toggle("Show \(provider.name)", isOn: Binding(
                        get: { preferences.enabled.contains(provider) }, set: { preferences.setEnabled($0, provider) }
                    ))
                    .labelsHidden()
                }
            }
        }
    }

    private func place(of provider: Provider) -> String {
        guard let tool = provider.tool else { return "Asked with your API key" }
        guard let found = tools.found else { return "Looking for \(tool.rawValue)…" }
        guard let path = found[tool]?.path else { return "\(tool.rawValue) was not found" }
        return path.hasPrefix(home.path + "/") ? "~" + path.dropFirst(home.path.count) : path
    }

    @ViewBuilder
    private func toolButtons(_ tool: Tool, for provider: Provider) -> some View {
        if tools.found != nil, tools.found?[tool] == nil { Link("Install", destination: tool.installPage) }
        Menu("Location") {
            Button("Choose…") { choose(tool) }
            Button("Find it by itself") { Task { await tools.choose(nil, for: tool) } }
                .disabled(preferences.chosenTools[tool] == nil)
        }
        .fixedSize()
        .accessibilityLabel("Location of \(tool.rawValue)")
    }

    private func orderButtons(for provider: Provider) -> some View {
        HStack(spacing: 2) {
            Button { preferences.move(provider, by: -1) } label: { Image(systemName: "chevron.up") }
                .help("Move up")
                .accessibilityLabel("Move \(provider.name) up")
                .disabled(provider == preferences.order.first)
            Button { preferences.move(provider, by: 1) } label: { Image(systemName: "chevron.down") }
                .help("Move down")
                .accessibilityLabel("Move \(provider.name) down")
                .disabled(provider == preferences.order.last)
        }
        .buttonStyle(.borderless)
    }

    private func choose(_ tool: Tool) {
        let panel = NSOpenPanel()
        panel.message = "Choose the \(tool.rawValue) command line tool."
        panel.prompt = "Choose"
        panel.showsHiddenFiles = true
        panel.treatsFilePackagesAsDirectories = true
        // Tools are often links into a folder with a version number, and only the link stays the same.
        panel.resolvesAliases = false
        panel.directoryURL = tools.found?[tool]?.deletingLastPathComponent()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Task { await tools.choose(url, for: tool) }
    }
}
