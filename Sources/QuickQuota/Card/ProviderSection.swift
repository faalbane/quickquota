import SwiftUI

/// One provider in the card: its limits, or the one thing to do about them.
struct ProviderSection: View {
    let provider: Provider
    let reading: Reading
    let now: Date
    let actions: CardActions

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            title
            if let limits = reading.limits { LimitGrid(limits: limits, isStale: reading.isStale, now: now) }
            switch reading {
            case .live: EmptyView()
            case .stale(_, let reason): if let reason { notice(reason, for: .failed(reason)) }
            case .missing(let problem): notice(problem.sentence(about: provider), for: problem)
            }
        }
        .onPlate()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(provider.name)
    }

    private var title: some View {
        HStack(spacing: 7) {
            Image(systemName: provider.symbol)
                .frame(width: 18)
                .foregroundStyle(.white.opacity(0.7))
                .accessibilityHidden(true)
            Text(provider.name).fontWeight(.semibold)
            if let plan = reading.limits?.plan {
                Text(plan)
                    .font(.caption2.weight(.medium))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.white.opacity(0.12), in: Capsule())
                    .accessibilityLabel("Plan: \(plan)")
            }
            Spacer()
            if let age = Wording().age(of: reading, now: now) {
                Text(age).font(.caption).foregroundStyle(.white.opacity(0.65))
            }
        }
    }

    private func notice(_ sentence: String, for problem: Problem) -> some View {
        HStack(spacing: 12) {
            Text(sentence)
                .font(.callout)
                .foregroundStyle(.white.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            NoticeButton(provider: provider, problem: problem, actions: actions)
        }
    }
}

/// The one thing to do when something is missing.
private struct NoticeButton: View {
    let provider: Provider
    let problem: Problem
    let actions: CardActions

    var body: some View {
        switch problem {
        case .signedOut:
            if let tool = provider.tool { Button("Sign in") { actions.signIn(tool) } }
        case .notInstalled:
            if let tool = provider.tool { Link("Install", destination: tool.installPage).buttonStyle(.bordered) }
        case .notConnected:
            Button(provider == .openrouter ? "Add key…" : "Connect…", action: actions.openSettings)
        case .failed:
            Button("Try again") { actions.retry(provider) }
        case .waiting:
            EmptyView()
        }
    }
}
