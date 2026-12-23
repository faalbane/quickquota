import Foundation

extension JSONDecoder {
    /// For what the tools say: names like `reset_time`, and dates as Unix seconds.
    static var forAnswers: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }
}
