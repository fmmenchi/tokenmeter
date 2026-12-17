import XCTest
@testable import TokenMeterCore

/// ADR 0017: what the command prints, and how it exits.
final class CommandOutputTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_793_534_400)
    private let none = TokenCounts(input: 1_000, output: 200, cacheRead: 0, cacheWrite: 0)

    private func window(_ name: String, left: Double?, scope: String? = nil, resetsIn: TimeInterval = 7_740) -> WindowUsage {
        WindowUsage(window: WindowSpec(name: name, duration: name == "5h" ? 5 * 3600 : 7 * 86_400, scope: scope), tokens: none,
                    remainingFraction: left, source: .reported, resetsAt: now.addingTimeInterval(resetsIn),
                    observedAt: now.addingTimeInterval(-60))
    }

    private func snapshot(age: TimeInterval = 120, display: BarsDisplay = .left) -> Snapshot {
        Snapshot(generatedAt: now.addingTimeInterval(-age), providers: [
            ProviderSnapshot(provider: Provider(rawValue: "claude"), title: "Claude",
                             windows: [window("5h", left: 0.72), window("7d", left: 0.58), window("7d", left: nil, scope: "Fable")],
                             plan: "Max 20x"),
        ], barsDisplay: display)
    }

    func testTheExitSaysFreshStaleOrMissing() {
        XCTAssertEqual(CommandOutput.exit(for: snapshot(age: 9 * 60), now: now), .fresh)
        XCTAssertEqual(CommandOutput.exit(for: snapshot(age: 11 * 60), now: now), .stale)
        XCTAssertEqual(CommandOutput.exit(for: nil, now: now), .missing)
    }

    func testTheTextHasALineForEachWindowAndTheAge() {
        let text = CommandOutput.quotaText(snapshot(), display: .left, now: now)
        XCTAssertTrue(text.hasPrefix("Claude (Max 20x)\n"))
        XCTAssertTrue(text.contains("5 hours"))
        XCTAssertTrue(text.contains("72% left"))
        XCTAssertTrue(text.contains("resets in 2h 9m"))
        XCTAssertTrue(text.contains("Weekly · Fable"))
        XCTAssertTrue(text.contains("unknown"))
        XCTAssertTrue(text.hasSuffix("Read 2m ago."))
    }

    func testTheTextFollowsTheReading() {
        XCTAssertTrue(CommandOutput.quotaText(snapshot(), display: .used, now: now).contains("28% used"))
    }

    func testTheJsonHasItsVersionAndBothFractions() throws {
        let data = try CommandOutput.quotaJSON(snapshot(), display: .left, now: now)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(object["version"] as? Int, 1)
        XCTAssertEqual(object["stale"] as? Bool, false)
        XCTAssertEqual(object["ageSeconds"] as? Int, 120)
        let providers = try XCTUnwrap(object["providers"] as? [[String: Any]])
        let windows = try XCTUnwrap(providers.first?["windows"] as? [[String: Any]])
        XCTAssertEqual(windows.first?["label"] as? String, "5 hours")
        XCTAssertEqual(windows.first?["left"] as? Double ?? 0, 0.72, accuracy: 1e-9)
        XCTAssertEqual(windows.first?["used"] as? Double ?? 0, 0.28, accuracy: 1e-9)
        XCTAssertEqual(windows.first?["tokens"] as? Int, 1_200)
        XCTAssertEqual(windows.last?["model"] as? String, "Fable")
    }

    func testTheStatsJsonCarriesTheCostAndWhetherItIsPartial() throws {
        let rules = [ProviderConfig.Usage.Family(contains: "opus", family: "Opus"),
                     ProviderConfig.Usage.Family(contains: "codex", family: "Codex")]
        let models = UsageStats.breakdown([UsageStore.ModelTotal(model: "claude-opus-5-5", input: 0, output: 1_000_000, messages: 1),
                                           UsageStore.ModelTotal(model: "codex-auto-review", input: 0, output: 1_000_000, messages: 1)],
                                          rules: rules)
        let stats = [ProviderStats(provider: Provider(rawValue: "claude"), windows: [], models: models, since: nil)]
        let data = try CommandOutput.statsJSON(stats, titles: [Provider(rawValue: "claude"): "Claude"], range: .month)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let provider = try XCTUnwrap((object["providers"] as? [[String: Any]])?.first)
        XCTAssertEqual(provider["costUSD"] as? Double ?? 0, 20, accuracy: 1e-9)
        XCTAssertEqual(provider["costIsPartial"] as? Bool, true)
        XCTAssertEqual(object["range"] as? String, "month")
        let text = CommandOutput.statsText(stats, titles: [Provider(rawValue: "claude"): "Claude"], range: .month)
        XCTAssertTrue(text.contains("the models with a price: ≈ $20.00"))
    }

    func testTheStatsSayHowManyWindowsResetEarly() throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let early = WindowOutcome(windowMinutes: 10_080, resetsAt: now, usedSeen: 12, approximate: false, usedBefore: [58])
        let weekly = WindowStats(windowMinutes: 10_080, outcomes: [early], closed: 5, hits: 0, lastHit: nil, lowestLeft: 30,
                                 approximate: 0, resetEarly: [early])
        let stats = [ProviderStats(provider: Provider(rawValue: "claude"), windows: [weekly], models: UsageStats.breakdown([], rules: []),
                                   since: nil)]
        let text = CommandOutput.statsText(stats, titles: [Provider(rawValue: "claude"): "Claude"], range: .month)
        XCTAssertTrue(text.contains("Weekly: reached 95% in 0 of 5 · reset early once"), text)
        let data = try CommandOutput.statsJSON(stats, titles: [Provider(rawValue: "claude"): "Claude"], range: .month)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let window = try XCTUnwrap(((object["providers"] as? [[String: Any]])?.first?["windows"] as? [[String: Any]])?.first)
        XCTAssertEqual(window["resetEarly"] as? Int, 1)
        XCTAssertEqual(CommandOutput.resetEarlyText(3), " · reset early 3 times")
        XCTAssertEqual(CommandOutput.resetEarlyText(0), "")
    }
}

/// ADR 0022: the command names the group of a window.
final class CommandOutputGroupTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func window(_ name: String, left: Double?, group: String? = nil, scope: String? = nil) -> WindowUsage {
        WindowUsage(window: WindowSpec(name: name, duration: name == "5h" ? 18000 : 604_800, scope: scope, group: group),
                    tokens: TokenCounts(), remainingFraction: left, source: left == nil ? .consumptionOnly : .reported,
                    resetsAt: left == nil ? nil : now.addingTimeInterval(7200), observedAt: left == nil ? nil : now.addingTimeInterval(-60))
    }

    private var antigravity: ProviderSnapshot {
        ProviderSnapshot(provider: Provider(rawValue: "antigravity"), title: "Antigravity",
                         windows: [window("7d", left: 0.63, group: "Gemini Models"), window("7d", left: 0.2, group: "Claude and GPT Models"),
                                   window("7d", left: 0.1, group: "Gemini Models", scope: "Flash")],
                         quotaUpdatedAt: now.addingTimeInterval(-60), setupHint: "install the Antigravity CLI (agy) and sign in",
                         countsTokens: false)
    }

    func testTheLabelHasTheGroupFirst() {
        XCTAssertEqual(CommandOutput.label(WindowSpec(name: "7d", duration: 604_800, group: "Gemini Models")), "Gemini Models · Weekly")
        XCTAssertEqual(CommandOutput.label(WindowSpec(name: "7d", duration: 604_800, scope: "Flash", group: "Gemini Models")), "Gemini Models · Weekly · Flash")
        XCTAssertEqual(CommandOutput.label(WindowSpec(name: "Daily limit", duration: 0, group: "Gemini Models")), "Gemini Models · Daily limit")
        XCTAssertEqual(CommandOutput.label(.week), "Weekly", "as before without a group")
    }

    func testTheTextNamesEachGroupAndTheJsonCarriesIt() throws {
        let snapshot = Snapshot(generatedAt: now, providers: [antigravity])
        let text = CommandOutput.quotaText(snapshot, display: .left, now: now)
        XCTAssertTrue(text.contains("Gemini Models · Weekly           63% left"), text)
        XCTAssertTrue(text.contains("Claude and GPT Models · Weekly   20% left"), text)
        XCTAssertTrue(text.contains("Gemini Models · Weekly · Flash   10% left"), text)
        XCTAssertFalse(text.contains("install the"), "a card with a figure says no hint")

        let data = try CommandOutput.quotaJSON(snapshot, display: .left, now: now)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let windows = try XCTUnwrap((json["providers"] as? [[String: Any]])?.first?["windows"] as? [[String: Any]])
        XCTAssertEqual(windows.map { $0["group"] as? String }, ["Gemini Models", "Claude and GPT Models", "Gemini Models"])
        XCTAssertEqual(windows.map { $0["name"] as? String }, ["7d", "7d", "7d"])
        XCTAssertEqual(windows[0]["tokens"] as? Int, 0)
    }

    func testACardThatCountsNoTokensAndHasNoFigureSaysItsHint() {
        let unknown = ProviderSnapshot(provider: Provider(rawValue: "antigravity"), title: "Antigravity",
                                       windows: [window("5h", left: nil), window("7d", left: nil)],
                                       setupHint: "install the Antigravity CLI (agy) and sign in", countsTokens: false)
        let text = CommandOutput.quotaText(Snapshot(generatedAt: now, providers: [unknown]), display: .left, now: now)
        XCTAssertTrue(text.contains("  Weekly    unknown"), text)
        XCTAssertTrue(text.contains("  install the Antigravity CLI (agy) and sign in"), text)
        let claude = ProviderSnapshot(provider: .claude, windows: [window("7d", left: nil)], setupHint: "turn it on")
        XCTAssertFalse(CommandOutput.quotaText(Snapshot(generatedAt: now, providers: [claude]), display: .left, now: now).contains("turn it on"),
                       "a card that counts tokens says its lines, as before")
    }

    func testTheStatsNameTheGroupOfEachWindow() throws {
        let gemini = WindowStats(windowMinutes: 10_080, outcomes: [], closed: 5, hits: 1, lastHit: nil, lowestLeft: 3, approximate: 0, group: "Gemini Models")
        let other = WindowStats(windowMinutes: 10_080, outcomes: [], closed: 0, hits: 0, lastHit: nil, lowestLeft: nil, approximate: 0, group: "Claude and GPT Models")
        let stats = [ProviderStats(provider: Provider(rawValue: "antigravity"), windows: [other, gemini],
                                   models: ModelBreakdown(shown: [], more: [], other: nil, total: 0, unknownTokens: 0), since: now)]
        let text = CommandOutput.statsText(stats, titles: [Provider(rawValue: "antigravity"): "Antigravity"], range: .month)
        XCTAssertTrue(text.contains("  Claude and GPT Models · Weekly: not observed"), text)
        XCTAssertTrue(text.contains("  Gemini Models · Weekly: reached 95% in 1 of 5"), text)
        let data = try CommandOutput.statsJSON(stats, titles: [:], range: .month)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let windows = try XCTUnwrap((json["providers"] as? [[String: Any]])?.first?["windows"] as? [[String: Any]])
        XCTAssertEqual(windows.map { $0["group"] as? String }, ["Claude and GPT Models", "Gemini Models"])
        XCTAssertEqual(windows.map { $0["name"] as? String }, ["7d", "7d"])
    }
}
