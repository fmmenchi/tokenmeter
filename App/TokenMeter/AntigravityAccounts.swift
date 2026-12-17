import Foundation
import TokenMeterCore

/// The Antigravity entries of the file, and what the fill of the CLI last gave for them (ADR 0022). The CLI has one login
/// for the Mac, so one run of the command serves every entry whose integration is the Antigravity CLI's; nothing here
/// touches the disk.
enum AntigravityAccounts {
    /// The entries whose integration is the Antigravity CLI's, in the file's order.
    static func entries(in providers: [ProviderConfig], integrations: Integrations) -> [ProviderConfig] {
        providers.filter { provider in
            guard let name = provider.integration else { return false }
            return integrations[name]?.tool == .antigravityCLI
        }
    }

    /// What the fill last gave, by entry, as the collector and the ingestor take it (ADR 0021): a reading that is not from
    /// a file, held in memory and lost at relaunch. A run that fails keeps the last reading, so the card stays, old.
    struct Live {
        private(set) var results: [Provider: FillResult] = [:]
        /// When the command last ran, whatever came of it.
        private(set) var lastRunAt: Date?

        /// What the collector takes: every entry's last result.
        var forCollector: [Provider: FillResult] { results }
        /// What the ingestor takes: the readings alone.
        var readings: [Provider: ProviderReading] { results.compactMapValues(\.reading) }

        /// Whether the command is due: at once for an entry it never ran for, else after the schedule's interval, the short one
        /// when the person asked (ADR 0021).
        func isDue(for providers: [Provider], schedule: FillSchedule, asked: Bool, now: Date) -> Bool {
            guard !providers.isEmpty else { return false }
            if providers.contains(where: { results[$0] == nil }) { return true }
            guard case .provider(let background, let atMostEvery) = schedule else { return true }
            guard let lastRunAt else { return true }
            let wait = asked ? atMostEvery : (background ?? .infinity)
            return now.timeIntervalSince(lastRunAt) >= wait
        }

        /// Records one run's result for each entry: a result without a reading keeps the reading the entry had.
        mutating func record(_ result: FillResult, for providers: [Provider], at now: Date) {
            lastRunAt = now
            for provider in providers {
                let kept = result.reading ?? results[provider]?.reading
                results[provider] = FillResult(outcome: result.outcome, reading: kept, unread: result.unread)
            }
        }
    }
}
