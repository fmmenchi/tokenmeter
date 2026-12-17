import XCTest
@testable import TokenMeterCore

final class UsageStatsTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()
    private let now = LogDate.parse("2026-11-02T12:00:00.000Z")!
    private let day: TimeInterval = 86_400
    private let week = 10_080
    private let rules: [ProviderConfig.Usage.Family] = [
        .init(contains: "fable", family: "Fable"), .init(contains: "sonnet", family: "Sonnet"),
        .init(contains: "opus", family: "Opus"), .init(contains: "haiku", family: "Haiku"),
    ]

    private func reading(minutes: Int = 10_080, resetsDaysAgo: Double, percent: Double, seenHoursBeforeEnd: Double? = 1,
                         scope: String? = nil, group: String? = nil, provider: Provider = .claude) -> UsageStore.Reading {
        let resets = now.addingTimeInterval(-resetsDaysAgo * day)
        return UsageStore.Reading(provider: provider, windowMinutes: minutes, scope: scope, group: group, resetsAt: resets, usedPercent: percent,
                                  firstObserved: resets.addingTimeInterval(-3 * day),
                                  lastObserved: seenHoursBeforeEnd.map { resets.addingTimeInterval(-$0 * 3_600) }, source: "live")
    }

    private func store() throws -> UsageStore {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return try UsageStore(url: folder.appendingPathComponent("usage.sqlite"))
    }

    // MARK: Groups (ADR 0022)

    func testTheOutcomesOfAGroupAreItsAloneAndTheWholesLeaveTheGroupsOut() {
        let readings = [
            reading(resetsDaysAgo: 7, percent: 60), reading(resetsDaysAgo: 7, percent: 90, group: "Gemini Models"),
            reading(resetsDaysAgo: 14, percent: 20, group: "Gemini Models"), reading(resetsDaysAgo: 7, percent: 10, group: "Claude and GPT Models"),
        ]
        XCTAssertEqual(UsageStats.outcomes(readings, windowMinutes: week, now: now, range: .lifetime, calendar: calendar).map(\.usedSeen), [60])
        XCTAssertEqual(UsageStats.outcomes(readings, windowMinutes: week, group: "Gemini Models", now: now, range: .lifetime,
                                           calendar: calendar).map(\.usedSeen), [90, 20])
    }

    func testAProviderWithGroupsHasTheStatsOfEachLengthForEachGroupByName() throws {
        let store = try store()
        let antigravity = Provider(rawValue: "antigravity")
        store.upsert((1...5).flatMap { week -> [UsageStore.Reading] in
            [reading(resetsDaysAgo: Double(week) * 7, percent: week == 1 ? 97 : 40, group: "Gemini Models", provider: antigravity),
             reading(resetsDaysAgo: Double(week) * 7, percent: 10, group: "Claude and GPT Models", provider: antigravity)]
        })
        let stats = UsageStats.stats(for: antigravity, windows: [300, week], families: [], store: store, range: .quarter, now: now, calendar: calendar)
        XCTAssertEqual(stats.windows.map(\.id), ["Claude and GPT Models/5h", "Gemini Models/5h", "Claude and GPT Models/7d", "Gemini Models/7d"],
                       "no stats of the provider as a whole: it has no reading of its own")
        XCTAssertEqual(stats.windows.map(\.group), ["Claude and GPT Models", "Gemini Models", "Claude and GPT Models", "Gemini Models"])
        XCTAssertEqual(stats.windows.map(\.closed), [0, 0, 5, 5])
        XCTAssertEqual(stats.windows.map(\.hits), [0, 0, 0, 1])
        XCTAssertEqual(stats.windows.map(\.name), ["5h", "5h", "7d", "7d"], "the name is the length's, as on the cards")
        XCTAssertEqual(UsageStats.verdict(stats.windows), Verdict(word: .stay, reason: .hitCeiling(window: "7d", hits: 1, closed: 5)))
    }

    func testAProviderWithoutGroupsHasTheStatsItHad() throws {
        let store = try store()
        store.upsert([reading(resetsDaysAgo: 7, percent: 60)])
        let stats = UsageStats.stats(for: .claude, windows: [300, week], families: rules, store: store, range: .quarter, now: now, calendar: calendar)
        XCTAssertEqual(stats.windows.map(\.id), ["5h", "7d"])
        XCTAssertEqual(stats.windows.map(\.group), [nil, nil])
    }

    // MARK: Windows

    func testOnlyClosedWindowsOfTheProviderAsAWholeAreCountedNewestFirst() {
        let readings = [
            reading(resetsDaysAgo: 14, percent: 30), reading(resetsDaysAgo: 7, percent: 60), reading(resetsDaysAgo: 0.5, percent: 80),
            reading(resetsDaysAgo: -2, percent: 10),
            reading(resetsDaysAgo: 7, percent: 99, scope: "Fable"),
            reading(minutes: 300, resetsDaysAgo: 1, percent: 50),
        ]
        let outcomes = UsageStats.outcomes(readings, windowMinutes: week, now: now, range: .lifetime, calendar: calendar)
        XCTAssertEqual(outcomes.map(\.usedSeen), [80, 60, 30], "open, scoped and other-length windows are left out")
        XCTAssertEqual(outcomes.map(\.leftAtMost), [20, 40, 70])
    }

    func testTheRangeCutsWhatClosedBeforeItsStart() {
        let readings = (1...14).map { reading(resetsDaysAgo: Double($0) * 7, percent: Double($0)) }
        func count(_ range: StatsRange) -> Int {
            UsageStats.outcomes(readings, windowMinutes: week, now: now, range: range, calendar: calendar).count
        }
        XCTAssertEqual(count(.month), 4, "28 to 31 days: windows that closed 7, 14, 21 and 28 days ago")
        XCTAssertEqual(count(.quarter), 13)
        XCTAssertEqual(count(.year), 14)
        XCTAssertEqual(count(.lifetime), 14)
    }

    func testTheCeilingIsHitAtNinetyFiveAndNotBefore() {
        let readings = [reading(resetsDaysAgo: 1, percent: 100), reading(resetsDaysAgo: 8, percent: 99),
                        reading(resetsDaysAgo: 15, percent: 95), reading(resetsDaysAgo: 22, percent: 94.9)]
        let outcomes = UsageStats.outcomes(readings, windowMinutes: week, now: now, range: .lifetime, calendar: calendar)
        XCTAssertEqual(outcomes.map(\.hit), [true, true, true, false], "a week left at 99% was rationed, not free")
    }

    func testAReadingSeenLongBeforeTheEndMayHaveEndedHigher() {
        let readings = [
            reading(resetsDaysAgo: 1, percent: 40, seenHoursBeforeEnd: 2),
            reading(resetsDaysAgo: 8, percent: 40, seenHoursBeforeEnd: 30),
            reading(resetsDaysAgo: 15, percent: 40, seenHoursBeforeEnd: nil),
        ]
        let outcomes = UsageStats.outcomes(readings, windowMinutes: week, now: now, range: .lifetime, calendar: calendar)
        XCTAssertEqual(outcomes.map(\.approximate), [false, true, true], "more than a tenth of the window before it ended, or never")
    }

    func testAWindowShorterThanADayLooksAtTheLastFourteenDaysWhateverTheRange() {
        let readings = (0..<40).map { reading(minutes: 300, resetsDaysAgo: Double($0) * 0.5 + 0.1, percent: 50) }
        func count(_ range: StatsRange) -> Int {
            UsageStats.outcomes(readings, windowMinutes: 300, now: now, range: range, calendar: calendar).count
        }
        XCTAssertEqual(count(.year), 28, "the windows that ended 0.1 to 13.6 days ago, not the 20 days the store holds")
        XCTAssertEqual(count(.lifetime), 28)
        XCTAssertEqual(count(.month), 28)
    }

    // MARK: Strips

    func testTheSlotsOfAWeeklyStripHaveAPlaceForEveryWindowOfTheRange() {
        let readings = [3.0, 10, 17.0035, 31].map { reading(resetsDaysAgo: $0, percent: 50) }
        let outcomes = UsageStats.outcomes(readings, windowMinutes: week, now: now, range: .lifetime, calendar: calendar)
        let stats = WindowStats(windowMinutes: week, outcomes: outcomes, closed: 4, hits: 0, lastHit: nil, lowestLeft: 50, approximate: 0)
        let slots = UsageStats.slots(stats, range: .quarter, since: nil, now: now)
        XCTAssertEqual(slots.count, 14, "never fewer than the 14 days of the 5 hours")
        XCTAssertEqual(slots.indices.filter { slots[$0].outcome != nil }, [9, 11, 12, 13],
                       "the newest is the latest boundary; 17 days and 5 minutes ago is still the slot of 17 days ago")
        XCTAssertEqual(slots[13].endsAt, now.addingTimeInterval(-3 * day), "a slot knows when its window ends")
        XCTAssertEqual(slots[12].endsAt, now.addingTimeInterval(-10 * day))
        XCTAssertEqual(UsageStats.slots(stats, range: .month, since: nil, now: now).count, 14,
                       "a month is shown with the weeks before it, up to 14")
        XCTAssertEqual(UsageStats.slots(stats, range: .year, since: nil, now: now).count, 52)
        XCTAssertEqual(UsageStats.slots(stats, range: .lifetime, since: now.addingTimeInterval(-30 * day), now: now).count, 14,
                       "at least 14, even when less has been kept")
        XCTAssertEqual(UsageStats.slots(stats, range: .lifetime, since: now.addingTimeInterval(-200 * day), now: now).count, 29,
                       "as many as fit between the first thing kept and now")
    }

    func testAStripHasNoSlotsUntilAWindowHasBeenSeenToEnd() {
        let stats = WindowStats(windowMinutes: week, outcomes: [], closed: 0, hits: 0, lastHit: nil, lowestLeft: nil, approximate: 0)
        XCTAssertEqual(UsageStats.slots(stats, range: .quarter, since: nil, now: now), [])
        let short = WindowStats(windowMinutes: 300, outcomes: [WindowOutcome(windowMinutes: 300, resetsAt: now.addingTimeInterval(-3_600),
                                                                             usedSeen: 10, approximate: false)],
                                closed: 1, hits: 0, lastHit: nil, lowestLeft: 90, approximate: 0)
        XCTAssertEqual(UsageStats.slots(short, range: .quarter, since: nil, now: now), [], "a short window is drawn by days")
    }

    func testTheDaysOfAShortWindowAreFourteenColumnsOldestFirst() {
        let readings = [reading(minutes: 300, resetsDaysAgo: 0.3, percent: 10), reading(minutes: 300, resetsDaysAgo: 0.1, percent: 20),
                        reading(minutes: 300, resetsDaysAgo: 1.2, percent: 30)]
        let outcomes = UsageStats.outcomes(readings, windowMinutes: 300, now: now, range: .month, calendar: calendar)
        let days = UsageStats.days(outcomes, now: now, calendar: calendar)
        XCTAssertEqual(days.count, 14)
        XCTAssertEqual(days[13].map(\.usedSeen), [10, 20], "today, the earlier window first")
        XCTAssertEqual(days[12].map(\.usedSeen), [30], "yesterday")
        XCTAssertEqual(days[11], [], "a day with no window is a column with nothing in it")
    }

    // MARK: Models

    func testAModelIsShownByFamilyAndASyntheticOneIsNotAModel() {
        XCTAssertEqual(UsageStats.family(of: "claude-fable-5-1", rules: rules), "Fable")
        XCTAssertEqual(UsageStats.family(of: "CLAUDE-Fable-5", rules: rules), "Fable", "without case")
        XCTAssertEqual(UsageStats.family(of: "gpt-6-astra", rules: rules), "gpt-6-astra", "no rule: as it is")
        XCTAssertNil(UsageStats.family(of: "<synthetic>", rules: rules))
        XCTAssertNil(UsageStats.family(of: nil, rules: rules))
        XCTAssertNil(UsageStats.family(of: "", rules: rules))
    }

    private func total(_ model: String?, _ output: Int, input: Int = 0) -> UsageStore.ModelTotal {
        UsageStore.ModelTotal(model: model, input: input, output: output, messages: 1)
    }

    func testVersionsOfAFamilyAddUpAndTheLargestComesFirst() {
        let result = UsageStats.breakdown([
            total("claude-fable-5", 30, input: 10), total("claude-fable-5-1", 50), total("claude-sonnet-5-5", 100),
            total("<synthetic>", 999), total(nil, 40),
        ], rules: rules)
        XCTAssertEqual(result.shown.map(\.name), ["Sonnet", "Fable"])
        XCTAssertEqual(result.shown.map(\.tokens), [100, 90])
        XCTAssertEqual(result.total, 190, "synthetic is dropped and the unknown model is in no share")
        XCTAssertEqual(result.unknownTokens, 40)
        XCTAssertEqual(result.shown.map(\.fraction).reduce(0, +), 1, accuracy: 0.0001)
    }

    func testTheFirstThreeAreShownThenMoreAndWhatIsSmallIsOther() {
        let result = UsageStats.breakdown([
            total("claude-fable-5", 400), total("claude-sonnet-5", 300), total("claude-opus-5", 200), total("claude-haiku-5", 90),
            total("other-a", 7), total("other-b", 3),
        ], rules: rules)
        XCTAssertEqual(result.shown.map(\.name), ["Fable", "Sonnet", "Opus"])
        XCTAssertEqual(result.more.map(\.name), ["Haiku"], "behind 'more'")
        XCTAssertEqual(result.other?.name, "Other")
        XCTAssertEqual(result.other?.tokens, 10, "under 2% of the total, added up")
        XCTAssertEqual(result.total, 1000)
    }

    func testNothingCountedGivesAnEmptyBreakdown() {
        let result = UsageStats.breakdown([total(nil, 5), total("<synthetic>", 5)], rules: rules)
        XCTAssertEqual(result.shown, [])
        XCTAssertEqual(result.total, 0)
        XCTAssertEqual(result.unknownTokens, 5)
    }

    // MARK: A provider

    func testAProviderCardIsDrawnFromTheStoreAndNeverFromAGuess() throws {
        let store = try store()
        // Ten closed 5-hour windows, three of which reached 100%, and a weekly window with a gap before it.
        store.upsert((1...10).map { reading(minutes: 300, resetsDaysAgo: Double($0) * 0.4, percent: $0 % 3 == 0 ? 100 : 50) })
        store.upsert([reading(resetsDaysAgo: 3, percent: 70), reading(resetsDaysAgo: 24, percent: 20)])
        store.insert([
            UsageStore.Message(provider: .claude, key: "a", at: now.addingTimeInterval(-2 * day), model: "claude-fable-5",
                               tokens: TokenCounts(input: 1, output: 9)),
            UsageStore.Message(provider: .claude, key: "b", at: now.addingTimeInterval(-60 * day), model: "claude-opus-5",
                               tokens: TokenCounts(input: 1, output: 9)),
        ])

        let stats = UsageStats.stats(for: .claude, windows: [300, week], families: rules, store: store, range: .month, now: now,
                                     calendar: calendar)

        let five = stats.windows[0]
        XCTAssertEqual(five.name, "5h")
        XCTAssertEqual(five.closed, 10)
        XCTAssertEqual(five.outcomes.count, 10, "the strip draws every window of the last fourteen days, not a few rows")
        XCTAssertEqual(five.hits, 3)
        XCTAssertEqual(five.lastHit, now.addingTimeInterval(-3 * 0.4 * day))
        let weekly = stats.windows[1]
        XCTAssertEqual(weekly.name, "7d")
        XCTAssertEqual(weekly.closed, 2, "the two windows are in the month, and the gap between them is not made up")
        XCTAssertEqual(weekly.outcomes.map(\.usedSeen), [70, 20])
        XCTAssertEqual(stats.models.shown.map(\.name), ["Fable"], "the Opus message is older than the month")
        XCTAssertEqual(stats.since, now.addingTimeInterval(-60 * day))
        XCTAssertEqual(stats.quotaSince, now.addingTimeInterval(-27 * day), "the quota is kept from its first reading, not from the oldest message")
    }

    func testAProviderWithNothingKeptSaysSo() throws {
        let stats = UsageStats.stats(for: .chatgpt, windows: [300, week], families: rules, store: try store(), range: .lifetime,
                                     now: now, calendar: calendar)
        XCTAssertNil(stats.since)
        XCTAssertEqual(stats.windows.map(\.closed), [0, 0])
        XCTAssertEqual(stats.models.total, 0)
    }

    // MARK: Verdict

    private func window(_ minutes: Int = 10_080, closed: Int, hits: Int = 0, lowest: Double? = 80, approximate: Int = 0) -> WindowStats {
        WindowStats(windowMinutes: minutes, outcomes: [], closed: closed, hits: hits, lastHit: nil, lowestLeft: lowest,
                    approximate: approximate)
    }

    func testThereIsNoVerdictUntilAWindowLengthHasEndedFourTimes() {
        XCTAssertEqual(UsageStats.verdict([window(closed: 3), window(300, closed: 2)]),
                       Verdict(word: .wait, reason: .fewWindows(window: "7d", seen: 3, needed: 4)))
        XCTAssertEqual(UsageStats.verdict([]), Verdict(word: .wait, reason: .fewWindows(window: nil, seen: 0, needed: 4)))
    }

    func testReachingTheCeilingIsStayAndNamesTheWindowThatWentThereMostOften() {
        XCTAssertEqual(UsageStats.verdict([window(closed: 5, hits: 1)]),
                       Verdict(word: .stay, reason: .hitCeiling(window: "7d", hits: 1, closed: 5)))
        XCTAssertEqual(UsageStats.verdict([window(closed: 4, hits: 1), window(300, closed: 30, hits: 2)]),
                       Verdict(word: .stay, reason: .hitCeiling(window: "7d", hits: 1, closed: 4)), "1 of 4 is more often than 2 of 30")
    }

    func testReachingTheCeilingOftenIsMoveUp() {
        XCTAssertEqual(UsageStats.verdict([window(300, closed: 33, hits: 6)]),
                       Verdict(word: .moveUp, reason: .tightPlan(window: "5h", hits: 6, closed: 33)))
        XCTAssertEqual(UsageStats.verdict([window(closed: 4, hits: 2)]).word, .moveUp, "2 of 4 weekly windows")
        XCTAssertEqual(UsageStats.verdict([window(closed: 4, hits: 1)]).word, .stay, "once is not often")
        XCTAssertEqual(UsageStats.verdict([window(300, closed: 20, hits: 2)]).word, .stay, "2 of 20 is 10%")
        XCTAssertEqual(UsageStats.verdict([window(300, closed: 20, hits: 3)]).word, .moveUp, "3 of 20 is exactly 15%")
    }

    func testTheWindowThatWentToTheCeilingMostOftenIsTheOneNamedForMoveUp() {
        XCTAssertEqual(UsageStats.verdict([window(closed: 4, hits: 2), window(300, closed: 12, hits: 8)]),
                       Verdict(word: .moveUp, reason: .tightPlan(window: "5h", hits: 8, closed: 12)))
    }

    func testAWindowShorterThanADayNeedsTwelveToCount() {
        XCTAssertEqual(UsageStats.verdict([window(300, closed: 11, hits: 11)]),
                       Verdict(word: .wait, reason: .fewWindows(window: "5h", seen: 11, needed: 12)))
        XCTAssertEqual(UsageStats.verdict([window(300, closed: 12, hits: 12)]).word, .moveUp)
    }

    func testAWindowLengthThatHasNotEndedEnoughTimesDoesNotCount() {
        let verdict = UsageStats.verdict([window(closed: 3, hits: 3), window(300, closed: 12, hits: 0, lowest: 90)])
        XCTAssertEqual(verdict, Verdict(word: .moveDown, reason: .plentyOfMargin(window: "5h", left: 90)),
                       "the three weekly windows that reached the ceiling are too few to say anything")
    }

    func testMoveDownNeedsAHundredMinusSixtyOfMarginAndReadingsSeenNearTheEnd() {
        XCTAssertEqual(UsageStats.verdict([window(closed: 4, lowest: 60)]).word, .moveDown, "exactly 60% left is enough")
        XCTAssertEqual(UsageStats.verdict([window(closed: 4, lowest: 59.9)]),
                       Verdict(word: .stay, reason: .littleMargin(window: "7d", left: 59.9)))
        XCTAssertEqual(UsageStats.verdict([window(closed: 4, lowest: 95, approximate: 1)]),
                       Verdict(word: .stay, reason: .incompleteReadings(window: "7d")),
                       "a window seen long before its end may have ended with less: it cannot say move down")
    }

    func testTheTightestWindowDecides() {
        let verdict = UsageStats.verdict([window(closed: 4, lowest: 90), window(300, closed: 12, lowest: 70)])
        XCTAssertEqual(verdict, Verdict(word: .moveDown, reason: .plentyOfMargin(window: "5h", left: 70)))
    }

    // MARK: All providers

    private func providerStats(_ provider: Provider, _ totals: [(String, Int)]) -> ProviderStats {
        ProviderStats(provider: provider, windows: [], models: UsageStats.breakdown(
            totals.map { UsageStore.ModelTotal(model: $0.0, input: 0, output: $0.1, messages: 1) }, rules: rules), since: nil)
    }

    func testAllProvidersShareOneTotalAndTheLargestComesFirst() {
        let shares = UsageStats.crossProviders([
            providerStats(.chatgpt, [("gpt-6", 200)]),
            providerStats(.claude, [("claude-opus-5", 600), ("claude-sonnet-5", 200)]),
            providerStats(Provider(rawValue: "empty"), []),
        ])
        XCTAssertEqual(shares.map(\.provider), [.claude, .chatgpt], "an empty provider is left out")
        XCTAssertEqual(shares.map(\.fraction), [0.8, 0.2])
        XCTAssertEqual(shares[0].models.map(\.name), ["Opus", "Sonnet"])
        XCTAssertEqual(shares[0].models.map(\.fraction), [0.6, 0.2], "a model's share is of all the tokens, not of its provider")
        XCTAssertEqual(shares[1].models.map(\.tokens), [200])
    }

    func testNothingCountedGivesNoShares() {
        XCTAssertEqual(UsageStats.crossProviders([providerStats(.claude, [])]), [])
        XCTAssertEqual(UsageStats.crossProviders([]), [])
    }

    // MARK: An early reset (ADR 0019)

    /// A reading of one moment, so the store can tell an early reset: `daysBeforeEnd` before the window's reset.
    private func seen(resetsDaysAgo: Double, percent: Double, daysBeforeEnd: Double) -> UsageStore.Reading {
        let resets = now.addingTimeInterval(-resetsDaysAgo * day)
        let at = resets.addingTimeInterval(-daysBeforeEnd * day)
        return UsageStore.Reading(provider: .claude, windowMinutes: week, resetsAt: resets, usedPercent: percent,
                                  firstObserved: at, lastObserved: at, source: "live")
    }

    private func weekly(_ store: UsageStore) -> WindowStats {
        UsageStats.stats(for: .claude, windows: [week], families: rules, store: store, range: .quarter, now: now,
                         calendar: calendar).windows[0]
    }

    func testAWindowThatResetEarlyShowsItsFigureSinceAndCountsItsUseInAll() throws {
        let store = try store()
        store.upsert([seen(resetsDaysAgo: 1, percent: 58, daysBeforeEnd: 5)])
        store.upsert([seen(resetsDaysAgo: 1, percent: 2, daysBeforeEnd: 4), seen(resetsDaysAgo: 1, percent: 12, daysBeforeEnd: 0.01)])
        let window = weekly(store)
        XCTAssertEqual(window.closed, 1, "one window, in two parts")
        let outcome = try XCTUnwrap(window.outcomes.first)
        XCTAssertEqual(outcome.usedSeen, 12, "the figure is the part after the reset")
        XCTAssertEqual(outcome.leftAtMost, 88)
        XCTAssertEqual(outcome.usedBefore, [58])
        XCTAssertEqual(outcome.usedInAll, 70)
        XCTAssertEqual(outcome.resetEarlyAt, now.addingTimeInterval(-5 * day))
        XCTAssertFalse(outcome.approximate, "the last part was seen near the end")
        XCTAssertEqual(window.lowestLeft, 30, "the verdict reads what was left of the window in all")
        XCTAssertEqual(window.resetEarly.count, 1)
    }

    func testAWindowWithOnePartCountsAsBefore() throws {
        let store = try store()
        store.upsert([seen(resetsDaysAgo: 1, percent: 40, daysBeforeEnd: 3), seen(resetsDaysAgo: 1, percent: 60, daysBeforeEnd: 0.01)])
        let outcome = try XCTUnwrap(weekly(store).outcomes.first)
        XCTAssertEqual(outcome.usedSeen, 60)
        XCTAssertEqual(outcome.usedInAll, 60)
        XCTAssertFalse(outcome.resetEarly)
        XCTAssertTrue(weekly(store).resetEarly.isEmpty)
    }

    func testTheCeilingIsReachedByTheUseInAllOfAWindowThatResetEarly() {
        let saved = WindowOutcome(windowMinutes: week, resetsAt: now, usedSeen: 40, approximate: false, usedBefore: [60])
        XCTAssertTrue(saved.hit, "60 before and 40 after: without the reset the plan would have stopped it")
        XCTAssertEqual(saved.leftInAll, 0, "never under 0")
        XCTAssertEqual(saved.leftAtMost, 60, "the strip still draws what was left since the reset")
        let under = WindowOutcome(windowMinutes: week, resetsAt: now, usedSeen: 30, approximate: false, usedBefore: [60])
        XCTAssertFalse(under.hit)
    }

    func testEarlyResetsCanMakeMoveUpAndNoLongerMakeMoveDown() throws {
        let store = try store()
        for weeksAgo in 0..<4 {
            let resets = 1 + Double(weeksAgo) * 7
            store.upsert([seen(resetsDaysAgo: resets, percent: 70, daysBeforeEnd: 5)])
            store.upsert([seen(resetsDaysAgo: resets, percent: 0, daysBeforeEnd: 4),
                          seen(resetsDaysAgo: resets, percent: 30, daysBeforeEnd: 0.01)])
        }
        let window = weekly(store)
        XCTAssertEqual(window.closed, 4)
        XCTAssertEqual(window.hits, 4, "each week used 100% in all")
        XCTAssertEqual(UsageStats.verdict([window]).word, .moveUp,
                       "read by the part after each reset, 70% was left every week: that said Move down")
    }

    func testAWindowThatResetEarlyTwiceAddsUpEveryPart() {
        let outcome = WindowOutcome(windowMinutes: week, resetsAt: now, usedSeen: 5, approximate: false, usedBefore: [50, 30])
        XCTAssertEqual(outcome.usedInAll, 85)
        XCTAssertFalse(outcome.hit)
    }
}
