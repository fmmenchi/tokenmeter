import XCTest
@testable import TokenMeterCore

/// ADR 0021's fill, built with ADR 0022: the outcomes, and a live reading joined to the files' reading.
final class FillTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func quota(used: Double, seen: TimeInterval?, minutes: Int? = 10080, group: String? = nil, scope: String? = nil,
                       name: String? = nil) -> ReportedQuota {
        ReportedQuota(usedPercent: used, windowMinutes: minutes, resetsAt: now.addingTimeInterval(86_400),
                      observedAt: seen.map { now.addingTimeInterval($0) }, scope: scope, group: group, windowName: name)
    }

    func testAResultCarriesWhatItSays() {
        let result = FillResult(outcome: .unavailable("agy is not installed"))
        XCTAssertEqual(result.outcome, .unavailable("agy is not installed"))
        XCTAssertNil(result.reading)
        XCTAssertEqual(result.unread, [])
        XCTAssertEqual(FillSchedule.provider(background: 600, atMostEvery: 60), .provider(background: 600, atMostEvery: 60))
        XCTAssertNotEqual(FillSchedule.everyPass, .provider(background: nil, atMostEvery: 60))
    }

    func testTheLatestObservationOfTheSameWindowWins() {
        let files = ProviderReading(quotas: [quota(used: 40, seen: -600)], quotaUpdatedAt: now.addingTimeInterval(-600))
        let newer = ProviderReading(quotas: [quota(used: 30, seen: -60)], quotaUpdatedAt: now.addingTimeInterval(-60))
        let joined = files.joining(newer)
        XCTAssertEqual(joined.quotas.map(\.usedPercent), [30], "a later, lower figure replaces: a provider can lower a limit")
        XCTAssertEqual(joined.quotaUpdatedAt, now.addingTimeInterval(-60))

        let older = ProviderReading(quotas: [quota(used: 90, seen: -3600)])
        XCTAssertEqual(files.joining(older).quotas.map(\.usedPercent), [40], "an older observation does not replace")
    }

    func testAtTheSameTimeTheHigherFigureWinsAndNoTimeGivesWay() {
        let files = ProviderReading(quotas: [quota(used: 40, seen: -60)])
        XCTAssertEqual(files.joining(ProviderReading(quotas: [quota(used: 45, seen: -60)])).quotas.map(\.usedPercent), [45])
        XCTAssertEqual(files.joining(ProviderReading(quotas: [quota(used: 35, seen: -60)])).quotas.map(\.usedPercent), [40])
        XCTAssertEqual(files.joining(ProviderReading(quotas: [quota(used: 99, seen: nil)])).quotas.map(\.usedPercent), [40],
                       "a quota with no time of observation loses to one with it")
        let undated = ProviderReading(quotas: [quota(used: 40, seen: nil)])
        XCTAssertEqual(undated.joining(ProviderReading(quotas: [quota(used: 10, seen: -60)])).quotas.map(\.usedPercent), [10])
        XCTAssertEqual(undated.joining(ProviderReading(quotas: [quota(used: 50, seen: nil)])).quotas.map(\.usedPercent), [50],
                       "both undated: the higher figure")
    }

    func testAWindowOnlyOneSideHasIsKeptAndTheGroupAndScopeTellWindowsApart() {
        let files = ProviderReading(events: [UsageEvent(provider: .claude, date: now, tokens: TokenCounts(output: 3))],
                                    quotas: [quota(used: 40, seen: -60)], plan: "Pro")
        let live = ProviderReading(quotas: [quota(used: 10, seen: 0, group: "Gemini Models"),
                                            quota(used: 20, seen: 0, group: "Gemini Models", scope: "Flash"),
                                            quota(used: 30, seen: 0, minutes: nil, group: "Gemini Models", name: "Daily limit")])
        let joined = files.joining(live)
        XCTAssertEqual(joined.quotas.map(\.usedPercent), [40, 10, 20, 30])
        XCTAssertEqual(joined.events.count, 1, "the events are the files'")
        XCTAssertEqual(joined.plan, "Pro", "and so is the plan")
        XCTAssertNil(joined.quotaUpdatedAt, "neither said when")
    }
}
