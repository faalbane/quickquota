import SwiftUI

/// The key that OpenRouter is asked with.
struct OpenRouterSettings: View {
    let key: OpenRouterKey
    @State private var typed = ""

    private static let keysPage = URL(string: "https://openrouter.ai/settings/keys")!

    var body: some View {
        Section("OpenRouter") {
            if key.isSaved {
                HStack {
                    ExplainedLabel(title: "Your API key is saved", text: "It is in your Keychain, and goes to openrouter.ai and nowhere else.")
                    Spacer()
                    Button("Remove", action: key.remove)
                }
            } else {
                HStack {
                    SecureField("API key", text: $typed, prompt: Text("sk-or-…")).onSubmit(save)
                    Button("Save", action: save).disabled(trimmed.isEmpty)
                }
                HStack {
                    Text("It stays in your Keychain, and goes to openrouter.ai and nowhere else.").foregroundStyle(Color.softText)
                    Spacer()
                    Link("Get a key", destination: Self.keysPage)
                }
                .font(.callout)
            }
            if let problem = key.problem { ProblemText(problem) }
        }
    }

    private var trimmed: String { typed.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func save() {
        guard !trimmed.isEmpty else { return }
        key.save(trimmed)
        typed = ""
    }
}
