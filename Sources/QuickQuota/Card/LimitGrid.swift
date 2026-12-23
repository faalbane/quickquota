import SwiftUI

/// The limits of one provider, two in a row, under the name of what they are for when there is more than one kind.
struct LimitGrid: View {
    let limits: Limits
    let isStale: Bool
    let now: Date

    private struct Group: Identifiable {
        let name: String?
        let windows: [LimitWindow]
        var id: String { name ?? "" }
    }

    var body: some View {
        ForEach(groups) { group in
            VStack(alignment: .leading, spacing: 8) {
                if let name = group.name { Text(name).font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.65)) }
                LazyVGrid(columns: Array(repeating: GridItem(spacing: 8, alignment: .topLeading), count: 2), alignment: .leading, spacing: 10) {
                    ForEach(Array(group.windows.enumerated()), id: \.offset) { LimitCell(window: $1, isStale: isStale, now: now) }
                }
            }
        }
        if limits.windows.isEmpty && limits.facts.isEmpty { fact("No limits reported.") }
        ForEach(limits.facts, id: \.self, content: fact)
    }

    /// In the order they came in.
    private var groups: [Group] {
        var names: [String?] = []
        for window in limits.windows where !names.contains(window.group) { names.append(window.group) }
        return names.map { name in Group(name: name, windows: limits.windows.filter { $0.group == name }) }
    }

    private func fact(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(.white.opacity(0.7))
    }
}

/// One limit: the ring, what it is called and when it starts again.
private struct LimitCell: View {
    let window: LimitWindow
    let isStale: Bool
    let now: Date

    var body: some View {
        HStack(spacing: 9) {
            Ring(percentLeft: window.percentLeft, isStale: isStale)
            VStack(alignment: .leading, spacing: 1) {
                Text(window.name).font(.callout.weight(.medium))
                Group {
                    if let detail = window.detail { Text(detail) }
                    if let resetsAt = window.resetsAt { Text(Wording().countdown(to: resetsAt, now: now)) }
                }
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.65))
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .help(window.resetsAt.map { "Resets \(Wording().when($0, now: now))" } ?? "")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(window.name)
        .accessibilityValue([window.detail, window.summary(now: now)].compactMap(\.self).joined(separator: ", "))
    }
}
