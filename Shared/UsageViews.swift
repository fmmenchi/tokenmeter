import SwiftUI
import TokenMeterCore

/// The moment a view is drawn for. The panel sets none and reads the clock; the widget sets the date of the entry of its timeline,
/// so an entry the system draws ahead of time reads as it will when it is shown (ADR 0002).
private struct RenderDateKey: EnvironmentKey {
    static let defaultValue: Date? = nil
}

extension EnvironmentValues {
    var renderDate: Date? {
        get { self[RenderDateKey.self] }
        set { self[RenderDateKey.self] = newValue }
    }
}

extension WindowUsage {
    /// Input + output tokens seen in the window. Cache reads are left out: they are ~98% of the
    /// raw total and say nothing about plan use.
    var tokensText: String { "\((tokens.input + tokens.output).compactTokens) tokens" }

    /// The line under the bar. A provider that counts no tokens (ADR 0022) has the same line with its "N tokens" part left out:
    /// not another form, because nothing is counted.
    func detailText(at now: Date, countsTokens: Bool = true) -> String {
        let tokens: String? = countsTokens ? tokensText : nil
        if source == .reported, remainingFraction == 0 {
            let quota = isStale(at: now) ? "last reported quota exhausted" : "quota exhausted"
            let reset: String?
            if let countdown = resetText(at: now) {
                reset = "resets \(countdown)"
            } else if let resetsAt, resetsAt <= now {
                reset = "reset expected \(resetsAt.formatted(date: .abbreviated, time: .shortened)) · awaiting update"
            } else {
                reset = nil
            }
            return [tokens, quota, reset].compactMap { $0 }.joined(separator: " · ")
        }
        return switch source {
        case .reported where isStale(at: now):
            [tokens, resetText(at: now).map { "resets \($0)" }, "quota may be lower"]
                .compactMap { $0 }.joined(separator: " · ")
        case .reported: [tokens, resetText(at: now).map { "resets \($0)" }].compactMap { $0 }.joined(separator: " · ")
        case .reset: "window reset · not used since"
        case .consumptionOnly: countsTokens ? "no quota · \(tokensText)" : "no quota"
        }
    }
}

extension ProviderSnapshot {
    /// The groups of models the windows are of, in the card's order; empty for a card without groups (ADR 0022).
    var groups: [String] { WidgetGauges.groups(of: self) }

    /// The windows that are not a model's limit, of one group or of the provider as a whole.
    func ownWindows(in group: String?) -> [WindowUsage] { windows.filter { $0.window.scope == nil && $0.window.group == group } }

    /// The limits of models that are part of `window`, resolved at `now`, in the card's order (ADR 0002, 0022).
    func models(of window: WindowUsage, at now: Date) -> [WindowUsage] {
        windows.filter { $0.window.scope != nil && $0.window.parentID == window.window.id }.map { resolved($0, at: now) }
    }
}

/// The name of a group of models over its windows (ADR 0022), as the provider gives it: in the caption weight and the secondary
/// colour, and a thin divider over every section but the first.
struct GroupHeader: View {
    let name: String
    let isFirst: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !isFirst { Divider() }
            Text(name).font(.caption.weight(.semibold)).captionColour().lineLimit(1)
        }
    }
}

extension WindowSpec {
    /// How a window is named for a person: the two the providers declare today, and any other by its own name.
    var label: String {
        switch name {
        case "5h": "5 hours"
        case "7d": "Weekly"
        default: name
        }
    }
}

extension Int {
    var compactTokens: String {
        switch self {
        case 1_000_000...: String(format: "%.1fM", Double(self) / 1_000_000)
        case 1_000...: String(format: "%.0fk", Double(self) / 1_000)
        default: String(self)
        }
    }
}

/// A thick, filled bar. SwiftUI's `ProgressView` collapses to a hairline in menus and widgets.
/// A `mark` is where the bar would end at a steady use (ADR 0002): the quota runs out before the reset when the bar ends
/// before it, and the mark is orange then. A figure that is out of date has its bar at half strength, and the mark with it.
struct QuotaBar: View {
    let fraction: Double?
    let tint: Color
    /// nil: the thickness of the skin's bar, or 10 points. A model's line passes 4 and is a plain line in every skin.
    var height: CGFloat?
    var mark: Pace?
    /// An estimated figure is drawn at half strength: the bar and its tick, not the icon of an event, which is an image of its own.
    var faded = false
    /// A bar with nothing in it is drawn empty. Without it a bar keeps the smallest sliver of a fill, so that one that is almost out is
    /// not drawn as if it were empty (the way `left` reads); `used` draws nothing when nothing is used (ADR 0006).
    var emptyIsEmpty = false
    @Environment(\.easterEgg) private var easterEgg
    @Environment(\.skinStyle) private var skin

    private var barHeight: CGFloat { height ?? skin.map { CGFloat($0.skin.barHeight) } ?? 10 }
    private var shape: BarShape { height == nil ? skin?.skin.shape ?? .pill : .pill }

    var body: some View {
        GeometryReader { proxy in
            SkinBarBody(fraction: fraction, tint: tint, shape: shape, track: skin?.track ?? Color.primary.opacity(0.15),
                        emptyIsEmpty: emptyIsEmpty)
            .opacity(faded ? 0.5 : 1)
            .frame(width: proxy.size.width, height: proxy.size.height)
            // The mark is drawn over the bar and takes no part in its size. Inside the same stack it made the stack taller than the
            // bar and the track and the fill, which are flexible, grew with it: a bar with a mark was 14 points thick, one without 10.
            // During an event the icon sits beside the tick, so the pace warning remains visible.
            .overlay(alignment: .leading) {
                if let mark, let easterEgg, height == nil {
                    EasterEggMark(egg: easterEgg, position: mark.aheadFraction, barWidth: proxy.size.width)
                        .offset(x: 24)
                        .accessibilityHidden(true)
                }
            }
            .overlay(alignment: .leading) {
                if let mark {
                    PaceTick(runsOut: mark.runsOut, height: proxy.size.height, reach: shape == .line ? 7 : 4)
                        .offset(x: proxy.size.width * min(max(mark.aheadFraction, 0), 1) - 1)
                        .accessibilityLabel("Where a steady use would put the bar")
                        .opacity(faded ? 0.5 : 1)
                }
            }
        }
        .frame(height: barHeight)
    }
}

struct WindowRow: View {
    let usage: WindowUsage
    @State private var hovering = false
    @Environment(\.skinStyle) private var skin
    @Environment(\.barsDisplay) private var display
    @Environment(\.renderDate) private var renderDate
    @Environment(\.easterEgg) private var easterEgg
    private var now: Date { renderDate ?? Date() }
    /// The icon of an event is 24 points tall: on a thin bar (3 points in One Dark) it sticks out more than the row leaves, so in the
    /// week of an event the bar takes 6 points of air above and below it.
    private var iconRoom: CGFloat { easterEgg != nil && showsPace && (skin?.skin.barHeight ?? 10) < 8 ? 6 : 0 }
    /// The limits of models that are part of this window, drawn right under its bar (ADR 0002).
    var models: [WindowUsage] = []
    /// Draw the mark on the bar and the hover that says when the quota runs out (ADR 0002). The widget does not.
    var showsPace = false
    /// Say in the detail line, in short, when the quota runs out (ADR 0002). It is the widget's answer: it has no hover.
    var showsRunOut = false
    /// False for a provider that counts no tokens (ADR 0022): the detail line says the quota alone.
    var countsTokens = true

    var body: some View {
        // The mark sticks out 2 points above and below its bar, so the panel leaves 2 more between the lines than the widget.
        VStack(alignment: .leading, spacing: showsPace ? 5 : 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(usage.window.label).font(.caption.weight(.medium))
                Spacer()
                // While the pointer is on the bar the figure says when the quota runs out (ADR 0002); the label does not move.
                let say = hovering && showsPace ? usage.paceFigureText(at: now) : nil
                Text(say ?? (usage.remainingFraction == nil ? "unknown" : "\(usage.figureText(display, at: now)) \(display.word)"))
                    .font(.caption.bold().monospacedDigit())
                    .foregroundStyle(say == nil ? Color.primary : usage.paceFigureStyle(at: now, warning: skin?.middle ?? .orange))
                    .id(say ?? "").transition(.opacity)
            }
            QuotaBar(fraction: usage.remainingFraction.map { display.fraction(remaining: $0) }, tint: tint,
                     mark: showsPace ? usage.pace(at: now).map(display.shown) : nil,
                     faded: usage.isApproximate(at: now), emptyIsEmpty: display == .used)
                .padding(.vertical, iconRoom)
                .hovered($hovering, enabled: showsPace)
            // A model's thin bar is 4 points tall in a row as tall as its text, so it has 4 points of air above and below it.
            // The last row gives the air below back, so the gap to the line under it is the one a bar of its own would have.
            ForEach(Array(models.enumerated()), id: \.element.window.id) { index, model in
                ScopedWindowRow(usage: model, showsPace: showsPace).padding(.bottom, index == models.count - 1 ? -4 : 0)
            }
            detail
            // The last two days of a week that still has half its quota or more: the rest would be wasted. The panel only.
            if showsPace, usage.hasPlentyLeftNearReset(at: now) {
                Text("Most of the week is still unused").font(.caption2.weight(.medium)).foregroundStyle(skin?.accent ?? .accentColor)
            }
        }
    }

    var tint: Color { usage.tint(in: skin) }

    /// The detail line. Where the quota would run out before the reset and the widget asks, the moment is in it, in short
    /// and in the notice colour: "3.4B tokens · out Thu 6 pm · resets in 3d 14h".
    @ViewBuilder private var detail: some View {
        if showsRunOut, usage.remainingFraction != 0, let phrase = usage.runsOutShortText(at: now) {
            (Text(countsTokens ? "\(usage.tokensText) · " : "") + Text(phrase).fontWeight(.semibold).foregroundColor(skin?.middle ?? .orange)
                + Text(usage.resetText(at: now).map { " · resets \($0)" } ?? ""))
                .font(.caption2).captionColour()
        } else {
            Text(usage.detailText(at: now, countsTokens: countsTokens)).font(.caption2).captionColour()
        }
    }
}

extension WindowUsage {
    var tint: Color {
        guard let remainingFraction else { return .gray }
        return remainingFraction < 0.15 ? .red : remainingFraction < 0.4 ? .orange : .green
    }

    /// The colour of the bar in the skin that is drawing it, or the system's where there is none.
    func tint(in skin: SkinStyle?) -> Color { skin?.tint(for: remainingFraction) ?? tint }
}

/// The corner that joins a model's line to the bar of the window it is part of.
private struct Bracket: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let radius: CGFloat = 3
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - radius))
        path.addQuadCurve(to: CGPoint(x: rect.minX + radius, y: rect.maxY), control: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        return path
    }
}

/// A model's limit, a part of the window above it: a bracket, the name, a thin bar and the figure on one line, right
/// under that window's bar (ADR 0002). The share of the week and the reset are in the help text.
struct ScopedWindowRow: View {
    let usage: WindowUsage
    @Environment(\.renderDate) private var renderDate
    private var now: Date { renderDate ?? Date() }
    /// Draw the mark on the thin bar and say in its figure when it runs out (ADR 0002). The widget does not.
    var showsPace = false
    @State private var hovering = false
    @Environment(\.skinStyle) private var skin
    @Environment(\.barsDisplay) private var display

    var body: some View {
        HStack(spacing: 6) {
            Bracket().stroke(Color.secondary.opacity(0.6), lineWidth: 1).frame(width: 8, height: 8).offset(y: -3)
            Text(usage.window.scope ?? "").font(.caption.weight(.medium)).lineLimit(1)
                .frame(minWidth: 30, alignment: .leading)
            QuotaBar(fraction: usage.remainingFraction.map { display.fraction(remaining: $0) }, tint: usage.tint(in: skin), height: 4,
                     mark: showsPace ? usage.pace(at: now).map(display.shown) : nil, emptyIsEmpty: display == .used)
            // The figure is as wide as what it says, and the bar gives way to it, smoothly (ADR 0002).
            let say = hovering && showsPace ? usage.paceFigureText(at: now) : nil
            Text(say ?? (usage.remainingFraction == nil ? "unknown" : "\(usage.figureText(display, at: now)) \(display.word)"))
                .font(.caption.bold().monospacedDigit())
                .foregroundStyle(say == nil ? Color.primary : usage.paceFigureStyle(at: now, warning: skin?.middle ?? .orange))
                .lineLimit(1).fixedSize()
                .id(say ?? "").transition(.opacity)
                .frame(minWidth: 54, alignment: .trailing)
        }
        .opacity(usage.isApproximate(at: now) ? 0.5 : 1)
        .padding(.leading, 6)
        .hovered($hovering, enabled: showsPace)
        .help([ "Part of \(WindowSpec(name: usage.window.name, duration: 0).label)",
                usage.resetText(at: now).map { "resets \($0)" }, usage.isApproximate(at: now) ? usage.observedAgoText(at: now).map { "seen \($0)" } : nil ]
            .compactMap { $0 }.joined(separator: " · "))
    }
}

/// The plan next to a provider's name: a soft fill, or an outline in the accent colour of a skin.
struct PlanChip: View {
    let plan: String
    /// The panel's cards use the small size; the stats use the one next to it.
    var font: Font = .caption2.weight(.medium)
    @Environment(\.skinStyle) private var skin

    var body: some View {
        if let skin {
            Text(plan).font(font).foregroundStyle(skin.accent)
                .padding(.horizontal, 6).padding(.vertical, 1)
                .overlay(Capsule().strokeBorder(skin.accent, lineWidth: 1))
        } else {
            Text(plan).font(font)
                .padding(.horizontal, 6).padding(.vertical, 1)
                .background(Capsule().fill(Color.primary.opacity(0.12)))
        }
    }
}

struct ProviderBlock: View {
    @Environment(\.renderDate) private var renderDate
    private var now: Date { renderDate ?? Date() }
    let snapshot: ProviderSnapshot
    /// How many problems have this provider as their topic; the widget only counts, the panel lists them.
    var problemCount = 0
    var showsPace = false
    var showsRunOut = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(snapshot.title).font(.subheadline.weight(.semibold))
                if let plan = snapshot.plan { PlanChip(plan: plan) }
                if problemCount > 0 { NoticeChip(count: problemCount) }
                // Only where there is a mark to explain: a provider whose windows cannot be estimated has none.
                if showsPace, snapshot.windows.contains(where: { $0.pace(at: now) != nil }) {
                    Spacer(minLength: 0)
                    PaceInfo()
                }
            }
            // A card whose windows are of groups of models has a section for each group (ADR 0022); any other, its windows alone.
            let groups: [String?] = snapshot.groups.isEmpty ? [nil] : snapshot.groups
            ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
                if let group { GroupHeader(name: group, isFirst: index == 0) }
                ForEach(snapshot.ownWindows(in: group), id: \.window.id) { window in
                    WindowRow(usage: snapshot.resolved(window, at: now), models: snapshot.models(of: window, at: now),
                              showsPace: showsPace, showsRunOut: showsRunOut, countsTokens: snapshot.countsTokens)
                }
            }
        }
    }
}

extension Snapshot {
    func problemCount(for provider: ProviderSnapshot) -> Int {
        problems.filter { $0.topic == provider.provider.rawValue }.count
    }
}
