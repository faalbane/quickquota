import Foundation

/// What `agy usage --json` says. Google does not document it, so anything in it may be missing.
struct AntigravityAnswer: Decodable {
    struct Command: Decodable { let data: Usage? }
    struct Usage: Decodable { let groups: [Group]? }

    struct Group: Decodable {
        let name: String?
        let buckets: [Bucket]?
    }

    struct Bucket: Decodable {
        let name: String?
        let window: String?
        let remainingFraction: Double?
        let remainingAmount: Amount?
        let resetTime: String?
    }

    /// Nobody says whether this is a number or a text.
    struct Amount: Decodable {
        let text: String?

        init(from decoder: any Decoder) throws {
            let value = try decoder.singleValueContainer()
            text = (try? value.decode(String.self)) ?? (try? value.decode(Double.self))?.formatted()
        }
    }

    let command: Command?

    var windows: [LimitWindow] {
        buckets.compactMap { group, name, bucket in
            bucket.remainingFraction.map { LimitWindow(group: group, name: name, percentLeft: $0 * 100, resetsAt: bucket.resetDate) }
        }
    }

    /// Limits that are counted. Nobody says how many there were, so there is no percentage.
    var facts: [String] {
        buckets.compactMap { group, name, bucket in
            guard bucket.remainingFraction == nil, let left = bucket.remainingAmount?.text else { return nil }
            return "\([group, name].compactMap(\.self).joined(separator: ", ")): \(left) left"
        }
    }

    /// All buckets with what they are called. The group only matters when there is more than one.
    private var buckets: [(group: String?, name: String, bucket: Bucket)] {
        let groups = command?.data?.groups ?? []
        return groups.flatMap { group in
            (group.buckets ?? []).map { (groups.count == 1 ? nil : group.name, group.title(of: $0), $0) }
        }
    }
}

private extension AntigravityAnswer.Group {
    func title(of bucket: AntigravityAnswer.Bucket) -> String {
        // Two limits for the same time only differ by their own names.
        let isAlone = (buckets ?? []).filter { $0.window == bucket.window }.count == 1
        let names = ["5h": "5 hours", "weekly": "Week"]
        return (isAlone ? bucket.window.flatMap { names[$0] } : nil) ?? bucket.name ?? "Limit"
    }
}

private extension AntigravityAnswer.Bucket {
    var resetDate: Date? {
        guard let resetTime else { return nil }
        // The formatter does not take fractions of a second unless they are always there.
        let seconds = resetTime.prefix { $0 != "." }
        let zone = resetTime.dropFirst(seconds.count).drop { $0 == "." || $0.isNumber }
        return ISO8601DateFormatter().date(from: String(seconds + zone))
    }
}
