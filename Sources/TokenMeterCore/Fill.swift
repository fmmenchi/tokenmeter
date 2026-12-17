import Foundation

/// One way the facts of an entry get in (ADR 0021): the files the entry names, or a tool of the provider that the app runs.
/// The common code knows only this. Written as ADR 0021 gives it, and built with the first fill that reaches a provider and
/// returns a reading (ADR 0022).
public protocol Fill: Sendable {
    var schedule: FillSchedule { get }
    func fill(_ request: FillRequest) async -> FillResult
}

public enum FillSchedule: Equatable, Sendable {
    /// It reads files on this Mac and nothing else: it runs at every pass.
    case everyPass
    /// It makes a tool of the provider act. `background`: seconds between two runs nobody asked for, nil when it runs only
    /// when the person asks. `atMostEvery`: seconds that must pass between two runs, also when asked.
    case provider(background: TimeInterval?, atMostEvery: TimeInterval)
}

public struct FillRequest: Sendable {
    public let since: Date
    public let now: Date
    /// True when the person asked, false at a pass or in the background.
    public let asked: Bool

    public init(since: Date, now: Date, asked: Bool) {
        self.since = since
        self.now = now
        self.asked = asked
    }
}

public struct FillResult: Sendable {
    public let outcome: FillOutcome
    /// What it read, whatever the outcome: a fill of files hands back its reading at every run.
    public let reading: ProviderReading?
    /// The parts it was to read and could not: "logs", "quota", "plan".
    public let unread: [String]

    public init(outcome: FillOutcome, reading: ProviderReading? = nil, unread: [String] = []) {
        self.outcome = outcome
        self.reading = reading
        self.unread = unread
    }
}

public enum FillOutcome: Equatable, Sendable {
    /// Something it observed is newer than at its last run: an event, or the time a quota was seen.
    case updated
    /// It ran, and nothing it observed is newer.
    case unchanged
    /// This way is not there: nothing it names exists on this Mac, or the command is not installed.
    case unavailable(String)
    /// It was there and went wrong.
    case failed(String)
}

extension ProviderReading {
    /// This reading, the files', with a reading that is not from a file put together (ADR 0021): for a quota of the same
    /// window, group and scope the latest observation wins, and at the same time the higher figure; a quota with no time of
    /// observation gives way to one with it; a quota only one side has is kept. The events, the history and the plan are the
    /// files'; the quota's time is the later of the two; a length a plan has not is one either side says.
    public func joining(_ live: ProviderReading) -> ProviderReading {
        var joined = self
        for quota in live.quotas {
            guard let index = joined.quotas.firstIndex(where: { $0.isSameWindow(as: quota) }) else {
                joined.quotas.append(quota)
                continue
            }
            if quota.wins(over: joined.quotas[index]) { joined.quotas[index] = quota }
        }
        joined.quotaUpdatedAt = [quotaUpdatedAt, live.quotaUpdatedAt].compactMap { $0 }.max()
        joined.absent = absent.union(live.absent)
        return joined
    }
}

extension ReportedQuota {
    /// The same window: the same length, or the same name when neither has one, the same group and the same scope.
    func isSameWindow(as other: ReportedQuota) -> Bool {
        windowMinutes == other.windowMinutes && windowName == other.windowName && group == other.group && scope == other.scope
    }

    /// Whether this quota replaces `other` for the same window: a later observation, or the higher figure at the same time.
    func wins(over other: ReportedQuota) -> Bool {
        switch (observedAt, other.observedAt) {
        case let (mine?, theirs?) where mine != theirs: return mine > theirs
        case (nil, .some): return false
        case (.some, nil): return true
        default: return usedPercent > other.usedPercent
        }
    }
}
