import Foundation
import Network
import os

/// A web server on this Mac for one test. It gives the same answer to everyone who asks for a path, and
/// remembers who asked.
final class LocalServer: Sendable {
    struct Answer: Sendable {
        var status = 200
        var headers = ""
        var body = ""
    }

    let url: URL
    private let listener: NWListener
    private let log: OSAllocatedUnfairLock<[String]>

    /// The full text of every request.
    var requests: [String] { log.withLock { $0 } }

    init(_ answers: [String: Answer]) async throws {
        let log = OSAllocatedUnfairLock(initialState: [String]())
        let settings = NWParameters.tcp
        settings.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        let listener = try NWListener(using: settings)
        listener.newConnectionHandler = { connection in
            connection.start(queue: .global())
            connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { data, _, _, _ in
                let request = String(decoding: data ?? Data(), as: UTF8.self)
                log.withLock { $0.append(request) }
                let path = request.split(separator: " ").dropFirst().first.map(String.init) ?? ""
                let answer = answers[path] ?? Answer(status: 404)
                let head = "HTTP/1.1 \(answer.status) x\r\nContent-Length: \(answer.body.utf8.count)\r\nConnection: close\r\n\(answer.headers)\r\n"
                connection.send(content: Data((head + answer.body).utf8), completion: .contentProcessed { _ in connection.cancel() })
            }
        }
        let port = try await withCheckedThrowingContinuation { (ready: CheckedContinuation<UInt16, any Error>) in
            listener.stateUpdateHandler = { state in
                switch state {
                case .ready: ready.resume(returning: listener.port?.rawValue ?? 0)
                case .failed(let error): ready.resume(throwing: error)
                default: return
                }
                listener.stateUpdateHandler = nil
            }
            listener.start(queue: .global())
        }
        self.log = log
        self.listener = listener
        url = URL(string: "http://127.0.0.1:\(port)/api/v1")!
    }

    deinit { listener.cancel() }
}
