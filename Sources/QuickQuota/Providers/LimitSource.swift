/// Something that can say how much is left of one provider's limits.
protocol LimitSource: Sendable {
    func limits() async throws(Problem) -> Limits
}
