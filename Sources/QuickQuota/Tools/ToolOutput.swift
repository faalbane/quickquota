import Foundation

/// What a tool writes to one of its outputs, as it comes in.
final class ToolOutput: Sendable {
    /// More than any answer QuickQuota asks for. The rest is read, so that the tool can go on, and dropped.
    private static let limit = 5_000_000

    private let chunks: AsyncStream<Data>
    private let channel: DispatchIO

    init(_ handle: FileHandle) {
        let queue = DispatchQueue(label: "co.nextuptechnologies.quickquota.output")
        let (chunks, more) = AsyncStream.makeStream(of: Data.self)
        self.chunks = chunks
        channel = DispatchIO(type: .stream, fileDescriptor: handle.fileDescriptor, queue: queue) { _ in try? handle.close() }
        channel.setLimit(lowWater: 1)
        channel.read(offset: 0, length: .max, queue: queue) { isDone, data, _ in
            if let data, !data.isEmpty { more.yield(Data(data)) }
            if isDone { more.finish() }
        }
    }

    /// Stops listening. Whoever waits for the end gets it now.
    func stop() { channel.close(flags: .stop) }

    func all() async -> Data {
        var all = Data()
        for await chunk in chunks where all.count < Self.limit { all.append(chunk) }
        return all
    }

    /// One line at a time, without the line breaks.
    var lines: AsyncStream<Data> {
        AsyncStream { continuation in
            let reading = Task {
                var line = Data()
                for await chunk in chunks where line.count < Self.limit {
                    let parts = chunk.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)
                    for (index, part) in parts.enumerated() {
                        // There is a line break before every part but the first.
                        if index > 0 {
                            continuation.yield(line)
                            line = Data()
                        }
                        line.append(part)
                    }
                }
                if !line.isEmpty { continuation.yield(line) }
                continuation.finish()
            }
            continuation.onTermination = { _ in reading.cancel() }
        }
    }
}
