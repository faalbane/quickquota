import Foundation

/// Asks OpenRouter about the person's key.
struct OpenRouter: LimitSource {
    let keys: any KeyStore
    var server = URL(string: "https://openrouter.ai/api/v1")!

    private static let session: URLSession = {
        // Keeps no cookies and nothing on disk.
        let settings = URLSessionConfiguration.ephemeral
        settings.timeoutIntervalForRequest = 20
        return URLSession(configuration: settings)
    }()

    func limits() async throws(Problem) -> Limits {
        guard let key = try keys.read() else { throw .notConnected }
        let answer = try await ask("key", for: OpenRouterKeyInfo.self, with: key)
        // Many keys are not allowed to see the balance of the account. The limits do not need it.
        let credits = try? await ask("credits", for: OpenRouterCredits.self, with: key)
        let now = Date()
        return Limits(windows: answer.windows(at: now), facts: answer.facts + [credits?.fact].compactMap(\.self), time: now)
    }

    private func ask<Answer: Decodable>(_ path: String, for: Answer.Type, with key: String) async throws(Problem) -> Answer {
        var request = URLRequest(url: server.appendingPathComponent(path))
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await Self.session.data(for: request, delegate: NoRedirects())
        } catch {
            throw .failed("OpenRouter could not be reached: \(error.localizedDescription)")
        }
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200:
            if let envelope = try? JSONDecoder.forAnswers.decode(Envelope<Answer>.self, from: data) { return envelope.data }
            throw .failed("OpenRouter answered in a way QuickQuota does not understand. A newer version of QuickQuota may help.")
        case 401:
            throw .failed("OpenRouter does not accept this key. Put a new one in Settings.")
        case 429:
            throw .failed("OpenRouter gets too many questions right now. QuickQuota will ask again later.")
        case let status:
            throw .failed("OpenRouter has a problem (\(status ?? 0)). QuickQuota will ask again later.")
        }
    }
}

private struct Envelope<Content: Decodable>: Decodable { let data: Content }

/// The key is meant for OpenRouter, so it does not follow a redirect to anywhere else.
private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest
    ) async -> URLRequest? { nil }
}
