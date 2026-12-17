import XCTest
@testable import TokenMeterCore

private struct Fake: ProviderSource {
    let info: ProviderInfo
    let reading: ProviderReading
    func read(since: Date) -> ProviderReading { reading }
}

/// ADR 0022: the collector takes what a fill that reaches a provider last gave, beside the files.
final class CollectorTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let antigravity = Provider(rawValue: "antigravity")

    private var source: Fake {
        Fake(info: ProviderInfo(provider: antigravity, title: "Antigravity", windows: [.session, .week],
                                setupHint: "install the Antigravity CLI (agy) and sign in", countsTokens: false),
             reading: ProviderReading())
    }

    private func quota(_ group: String, used: Double, seen: TimeInterval = -60) -> ReportedQuota {
        ReportedQuota(usedPercent: used, windowMinutes: 10080, resetsAt: now.addingTimeInterval(86_400),
                      observedAt: now.addingTimeInterval(seen), group: group)
    }

    func testALiveReadingReachesTheCardWithItsGroupsAndItsTime() {
        let reading = ProviderReading(quotas: [quota("Gemini Models", used: 37), quota("Claude and GPT Models", used: 80)],
                                      quotaUpdatedAt: now.addingTimeInterval(-60))
        let snapshot = Collector(sources: [source]).snapshot(live: [antigravity: FillResult(outcome: .updated, reading: reading)], now: now)
        let card = snapshot.providers[0]
        XCTAssertEqual(card.windows.map(\.window.id), ["Gemini Models/7d", "Claude and GPT Models/7d"])
        XCTAssertEqual(card.windows.map { Int(($0.remainingFraction ?? 0) * 100 + 0.5) }, [63, 20])
        XCTAssertEqual(card.quotaUpdatedAt, now.addingTimeInterval(-60))
        XCTAssertEqual(card.setupHint, "install the Antigravity CLI (agy) and sign in", "the hint is the entry's: it is shown only without a quota")
        XCTAssertFalse(card.countsTokens)
        XCTAssertNil(card.plan)
    }

    func testWithoutAFillTheCardIsTheFilesAlone() {
        let card = Collector(sources: [source]).snapshot(now: now).providers[0]
        XCTAssertEqual(card.windows.map(\.window.id), ["5h", "7d"])
        XCTAssertEqual(card.windows.map(\.remainingFraction), [nil, nil])
        XCTAssertEqual(card.setupHint, "install the Antigravity CLI (agy) and sign in")
    }

    func testAnUnavailableReasonIsTheHintWhileNothingReportsAQuota() {
        let unavailable = FillResult(outcome: .unavailable("not available with a Gemini API key login"))
        let card = Collector(sources: [source]).snapshot(live: [antigravity: unavailable], now: now).providers[0]
        XCTAssertEqual(card.setupHint, "not available with a Gemini API key login")
        XCTAssertEqual(card.windows.map(\.remainingFraction), [nil, nil])

        // A file reports the quota: the entry's hint stays, whatever the fill says.
        let files = Fake(info: ProviderInfo(provider: .claude, title: "Claude", windows: [.week], setupHint: "turn it on"),
                         reading: ProviderReading(quotas: [ReportedQuota(usedPercent: 10, windowMinutes: 10080,
                                                                         resetsAt: now.addingTimeInterval(3600), observedAt: now)]))
        let claude = Collector(sources: [files]).snapshot(live: [.claude: FillResult(outcome: .unavailable("gone"))], now: now).providers[0]
        XCTAssertEqual(claude.setupHint, "turn it on")
    }

    func testAFailedResultWithTheLastReadingKeptLeavesItOnTheCard() {
        let kept = ProviderReading(quotas: [quota("Gemini Models", used: 37, seen: -1800)], quotaUpdatedAt: now.addingTimeInterval(-1800))
        let failed = FillResult(outcome: .failed("dial tcp: no such host"), reading: kept)
        let card = Collector(sources: [source]).snapshot(live: [antigravity: failed], now: now).providers[0]
        XCTAssertEqual(card.windows.map(\.window.id), ["Gemini Models/7d"])
        XCTAssertTrue(card.windows[0].isStale(at: now), "old, and said so")
        XCTAssertEqual(card.setupHint, "install the Antigravity CLI (agy) and sign in", "a failure says nothing of itself")
    }

    func testAResultForAnotherEntryChangesNothingHere() {
        let other = FillResult(outcome: .updated, reading: ProviderReading(quotas: [quota("Gemini Models", used: 37)]))
        let card = Collector(sources: [source]).snapshot(live: [.claude: other], now: now).providers[0]
        XCTAssertEqual(card.windows.map(\.window.id), ["5h", "7d"])
    }
}
