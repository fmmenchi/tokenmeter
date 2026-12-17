import Foundation

/// Collects every provider into one snapshot. It names no provider (ADR 0003).
public struct Collector: Sendable {
    public var sources: [any ProviderSource]

    public init(sources: [any ProviderSource] = Providers.standard()) {
        self.sources = sources
    }

    /// The snapshot of every source, with what the fills that reach a provider last gave for each entry (ADR 0021, 0022):
    /// a live reading is put together with the files' reading by the rule of ADR 0021, and the reason a fill is
    /// `unavailable` is the card's hint while nothing reports a quota. A `failed` fill changes nothing: its last reading, if
    /// the caller kept it, is still the one given here.
    public func snapshot(live: [Provider: FillResult] = [:], now: Date = Date()) -> Snapshot {
        let since = now.addingTimeInterval(-WindowSpec.week.duration)
        let providers = sources.map { source -> ProviderSnapshot in
            var reading = source.read(since: since)
            var hint = source.info.setupHint
            if let result = live[source.info.provider] {
                if let liveReading = result.reading { reading = reading.joining(liveReading) }
                if case .unavailable(let reason) = result.outcome, reading.quotas.isEmpty { hint = reason }
            }
            return SnapshotBuilder.providerSnapshot(
                provider: source.info.provider, title: source.info.title, events: reading.events,
                windows: source.info.windows, reported: reading.quotas, plan: reading.plan,
                quotaUpdatedAt: reading.quotaUpdatedAt, setupHint: hint, absent: reading.absent,
                countsTokens: source.info.countsTokens, now: now)
        }
        return Snapshot(generatedAt: now, providers: providers)
    }
}
