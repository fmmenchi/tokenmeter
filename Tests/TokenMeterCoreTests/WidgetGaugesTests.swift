import XCTest
@testable import TokenMeterCore

/// A widget per account (ADR 0018): the card it shows and its gauges, at most two, each with the limits of its models.
final class WidgetGaugesTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 2_000_000)

    private func window(_ name: String, left: Double?, scope: String? = nil, group: String? = nil) -> WindowUsage {
        WindowUsage(window: WindowSpec(name: name, duration: name == "5h" ? 18000 : 604_800, scope: scope, group: group), tokens: TokenCounts(),
                    remainingFraction: left, source: .reported, resetsAt: now.addingTimeInterval(3600),
                    observedAt: now.addingTimeInterval(-60))
    }

    private func card(_ id: String, _ windows: [WindowUsage]) -> ProviderSnapshot {
        ProviderSnapshot(provider: Provider(rawValue: id), title: id, windows: windows)
    }

    func testTheGaugesAreTheFirstTwoWindowsThatAreNotAModelsLimit() {
        let claude = card("claude", [window("5h", left: 0.62), window("7d", left: 0.4, scope: "Fable"), window("7d", left: 0.4),
                                     window("30d", left: 0.9)])
        let gauges = WidgetGauges.gauges(of: claude, at: now)
        XCTAssertEqual(gauges.map(\.window.window.name), ["5h", "7d"], "the card's order, two at most")
    }

    func testACardWithOneWindowHasOneGauge() {
        XCTAssertEqual(WidgetGauges.gauges(of: card("chatgpt", [window("7d", left: 0.45)]), at: now).count, 1)
    }

    func testTheModelsOfAWindowGoWithItsGaugeAndTheLowestIsNamed() {
        let claude = card("claude", [window("5h", left: 0.62), window("7d", left: 0.4), window("7d", left: 0.55, scope: "Opus"),
                                     window("7d", left: 0.06, scope: "Fable"), window("7d", left: nil, scope: "Sonnet")])
        let gauges = WidgetGauges.gauges(of: claude, at: now)
        XCTAssertEqual(gauges[0].models, [], "the 5 hours have no model")
        XCTAssertEqual(gauges[1].models.compactMap(\.window.scope), ["Opus", "Fable", "Sonnet"])
        XCTAssertEqual(gauges[1].lowestModel?.window.scope, "Fable", "a model with no figure is not the lowest")
    }

    func testAModelOfAWindowNotDrawnIsLeftOut() {
        let claude = card("claude", [window("5h", left: 0.6), window("7d", left: 0.4), window("30d", left: 0.9),
                                     window("30d", left: 0.1, scope: "Fable")])
        XCTAssertEqual(WidgetGauges.gauges(of: claude, at: now).flatMap(\.models), [])
    }

    /// ADR 0022: a card whose windows are of groups shows one group at a time.
    func testTheGaugesOfACardWithGroupsAreOneGroupsAndTheFirstWhenNoneIsChosen() {
        let antigravity = card("antigravity", [window("5h", left: 0.9, group: "Gemini Models"), window("7d", left: 0.63, group: "Gemini Models"),
                                               window("7d", left: 0.1, scope: "Flash", group: "Gemini Models"),
                                               window("5h", left: 0.5, group: "Claude and GPT Models"), window("7d", left: 0.2, group: "Claude and GPT Models")])
        XCTAssertEqual(WidgetGauges.groups(of: antigravity), ["Gemini Models", "Claude and GPT Models"])
        let first = WidgetGauges.gauges(of: antigravity, at: now)
        XCTAssertEqual(first.map(\.window.window.id), ["Gemini Models/5h", "Gemini Models/7d"])
        XCTAssertEqual(first[1].models.map(\.window.scope), ["Flash"], "the model of this group's window")
        let other = WidgetGauges.gauges(of: antigravity, group: "Claude and GPT Models", at: now)
        XCTAssertEqual(other.map(\.window.window.id), ["Claude and GPT Models/5h", "Claude and GPT Models/7d"])
        XCTAssertEqual(other.flatMap(\.models), [])
        XCTAssertEqual(WidgetGauges.gauges(of: antigravity, group: "Gone", at: now).map(\.window.window.group), ["Gemini Models", "Gemini Models"],
                       "a group no longer there: the first")
        let claude = card("claude", [window("5h", left: 0.62), window("7d", left: 0.4)])
        XCTAssertEqual(WidgetGauges.groups(of: claude), [])
        XCTAssertEqual(WidgetGauges.gauges(of: claude, group: "Gemini Models", at: now).count, 2, "a card without groups ignores the choice")
    }

    func testTheCardIsTheChosenOneOrTheFirst() {
        let snapshot = Snapshot(generatedAt: now, providers: [card("claude-work", []), card("chatgpt", [])])
        XCTAssertEqual(WidgetGauges.card(withID: "chatgpt", in: snapshot)?.provider.rawValue, "chatgpt")
        XCTAssertEqual(WidgetGauges.card(withID: nil, in: snapshot)?.provider.rawValue, "claude-work", "no account chosen: the first")
        XCTAssertNil(WidgetGauges.card(withID: "claude-home", in: snapshot), "a removed or hidden account is not replaced")
    }
}
