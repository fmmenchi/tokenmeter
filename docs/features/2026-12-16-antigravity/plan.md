---
title: Antigravity, plan
sidebar_label: Plan
sidebar_position: 3
---

# Antigravity, plan

How the [proposal](./proposal.md) is built. The structural decisions, a window that belongs to a group and a quota read from a
command as the first fill of ADR 0021, are [ADR 0022](../../adr/0022-a-quota-from-a-command-and-the-group-of-a-window.md).

## The rules

- **A group is a dimension of a window**: `WindowSpec.group`, the name as `agy` gives it, in the id as `group/name`. Every
  surface that lists a card's windows lists them with their group: the panel's card draws a section for each, the stats a
  section for each, the widget one group, the menu bar the lowest of all, a notice and the command name it.
- **The command is a fill** of ADR 0021, built as written there: `provider(background: 600, atMostEvery: 60)`. `Meter` runs
  it as it runs `/usage` (ADR 0015), keeps its last result for each entry and hands it to the collector; the reading is in
  memory only, lost at a relaunch, and written to the store as `live`.
- **The parser reads tolerantly** (the formats are not contracts): a bucket without a fraction is a window with no figure, a
  bucket whose `window` is not known is a window named by the bucket, a group without buckets is left out, a reset time that
  cannot be read leaves the window without one. The exact JSON seen on 2026-12-17 is a fixture, with the numbers changed.
- **The card without tokens**: an entry with no `log` counts none, the snapshot says so, and the detail line is the same line
  without "N tokens ·"; the stats card says "No tokens are counted: the Antigravity CLI keeps no readable log."
- **An account without a folder**: `AccountTool.antigravityCLI`, `hasFolder` false; the sheet shows a Login line from
  `agy login --status`, run when the sheet or the Accounts tab shows it; the banner of a folder nobody named says "The
  Antigravity CLI is not in providers.json" when `~/.gemini/antigravity-cli/cli.log` exists and no entry has the tool.
- **The seed** gains the `antigravity` entry; an existing file is not migrated.
- **The store** goes to schema 6, a `grp` column in the key of `readings`; the stats are computed for each group.
- **The widget** gets a second parameter, the group, dependent on the account; the small size writes the account over the
  group on two lines, the medium size on one.
- **What's new** gets an entry for the version that brings it, 0.20.0. The welcome's Accounts page names the third tool.
- **Not built**, said in the ADR: the bucket that is a count. Its state stays in the proposal until one is seen.

## How the data flows

```mermaid
flowchart LR
    agy["agy usage --json"] -->|every 10 min, on Refresh| Fill["AntigravityUsageFill"]
    Fill -->|FillResult: reading or outcome| Meter
    Meter -->|live readings| Collector
    Files["providers.json entries, their files"] --> Collector
    Collector -->|ProviderSnapshot with grouped windows| Snapshot
    Snapshot --> Panel["Panel: a section per group"]
    Snapshot --> Widget["Widget: one group"]
    Snapshot --> MenuBar["Menu bar: the lowest"]
    Snapshot --> Notices["Notices: the group in the title"]
    Snapshot --> CLI["tokenmeter command"]
    Meter -->|record live| Ingestor["UsageIngestor"]
    Ingestor --> Store["UsageStore, schema 6: readings.grp"]
    Store --> Stats["UsageStats: a WindowStats per group and length"]
    Stats --> StatsView["Stats view: a section per group"]
```

```mermaid
classDiagram
    class WindowSpec {
        name
        duration
        scope
        group
        id = group/name:scope
    }
    class ReportedQuota {
        usedPercent
        windowMinutes
        resetsAt
        observedAt
        scope
        group
    }
    class ProviderSnapshot {
        windows
        countsTokens
    }
    class Fill {
        <<protocol>>
        schedule
        fill(request)
    }
    class AntigravityUsageFill {
        executable
        fill(request)
    }
    class Reading {
        provider
        windowMinutes
        scope
        group
        resetsAt
    }
    Fill <|.. AntigravityUsageFill
    AntigravityUsageFill --> ReportedQuota : quotas with group
    ReportedQuota --> WindowSpec : builder
    WindowSpec --> ProviderSnapshot
    ReportedQuota --> Reading : ingestor, source live
```

## Where each thing goes

| Layer  | Folder                             | What                                                                                                   |
| :----- | :--------------------------------- | :----------------------------------------------------------------------------------------------------- |
| Core   | `Sources/TokenMeterCore/`          | `Snapshot`, `Models`: the group; `Fill`: ADR 0021's types and the join of a live reading               |
| Core   | `Sources/TokenMeterCore/`          | `AntigravityUsage`: locate `agy`, run it, parse the answer, read the login status                      |
| Core   | `Sources/TokenMeterCore/`          | `Collector`: live readings; `ProviderSource`, `ConfiguredSource`: `countsTokens`                       |
| Core   | `Sources/TokenMeterCore/`          | `UsageStore` schema 6; `UsageIngestor.record`; `UsageStats` per group; `WidgetGauges`; `CommandOutput` |
| Core   | `Sources/TokenMeterCore/`          | `ProviderConfig`: the tool; `DefaultProviders`: the seed entry; `WhatsNew`                             |
| Core   | `Sources/TokenMeterCore/Problems/` | `AntigravityIntegration`; `AccountFolders`: the state folder; `AppProblems`: the banner's words        |
| Tests  | `Tests/TokenMeterCoreTests/`       | one file per core file touched, the fixture of the command's answer                                    |
| App    | `App/TokenMeter/`                  | `Meter`: the clock, the results, the login; `AntigravityAccounts`; `StatsView`; `Notifier`; `Welcome`  |
| App    | `App/TokenMeter/Accounts/`         | `AccountSheet`, `AccountList`, `AccountsTab`: the third tool and its Login line                        |
| Shared | `Shared/`                          | `UsageViews`: sections and the detail line; `GaugeWidgetView`: the two-line title; `ArrangeableCard`   |
| Widget | `Widget/TokenMeterWidget/`         | the group parameter and its query; the entry carries the group                                         |
| Docs   | `docs/use/`, `docs/develop/`       | Accounts, Configure providers, the changelog; Data sources, Add a provider; `.agents/doc/architecture` |

## Commits

| #   | Commit                                                            | Files                                                                       |
| :-- | :---------------------------------------------------------------- | :-------------------------------------------------------------------------- |
| 1   | `docs(adr): a quota from a command, and the group of a window`    | ADR 0022, the feature's `index.md`                                          |
| 2   | `docs(features): plan the antigravity card`                       | `plan.md`                                                                   |
| 3   | `feat(core): a window can belong to a group`                      | `Snapshot.swift`, `Models.swift`, `SnapshotTests.swift`                     |
| 4   | `feat(core): the builder draws a grouped quota`                   | `Snapshot.swift`, `SnapshotTests.swift`                                     |
| 5   | `feat(core): the fill of adr 0021, and a live reading joined`     | `Fill.swift`, `FillTests.swift`                                             |
| 6   | `feat(core): the antigravity command, found, run and parsed`      | `AntigravityUsage.swift`, `AntigravityUsageTests.swift`                     |
| 7   | `feat(core): an entry says whether it counts tokens`              | `ProviderSource.swift`, `ConfiguredSource.swift`, `ConfiguredSourceTests`   |
| 8   | `feat(core): the collector takes a live reading`                  | `Collector.swift`, `CollectorTests.swift`                                   |
| 9   | `feat(core): the store keeps a window's group`                    | `UsageStore.swift`, `UsageStoreTests.swift`                                 |
| 10  | `feat(core): the ingestor records a live reading`                 | `UsageIngestor.swift`, `UsageIngestorTests.swift`                           |
| 11  | `feat(core): the stats of each group`                             | `UsageStats.swift`, `UsageStatsTests.swift`                                 |
| 12  | `feat(core): the command names the group`                         | `CommandOutput.swift`, `CommandOutputTests.swift`                           |
| 13  | `feat(core): the widget's gauges of one group`                    | `WidgetGauges.swift`, `WidgetGaugesTests.swift`                             |
| 14  | `feat(core): the seed has the antigravity entry`                  | `DefaultProviders.swift`, `ProviderTests.swift`                             |
| 15  | `feat(core): the antigravity cli is a tool of accounts`           | `ProviderConfig.swift`, `AccountFolders.swift`, `AccountFoldersTests.swift` |
| 16  | `feat(core): the antigravity integration and its banner`          | `AntigravityIntegration.swift`, `AppProblems.swift`, `ProblemDetectorTests` |
| 17  | `feat(core): what's new says antigravity`                         | `WhatsNew.swift`                                                            |
| 18  | `feat(app): the meter runs the antigravity fill`                  | `Meter.swift`, `AntigravityAccounts.swift`                                  |
| 19  | `feat(app): the card draws a section for each group`              | `UsageViews.swift`, `ArrangeableCard.swift`                                 |
| 20  | `feat(app): the stats card draws the groups`                      | `StatsView.swift`                                                           |
| 21  | `feat(app): a notice names the group`                             | `Notifier.swift`                                                            |
| 22  | `feat(widget): the widget shows one group of a card`              | `AccountIntent.swift`, `TokenMeterWidget.swift`, `GaugeWidgetView.swift`    |
| 23  | `feat(app): accounts know the antigravity login`                  | `AccountSheet.swift`, `AccountList.swift`, `AccountsTab.swift`              |
| 24  | `feat(app): the welcome names the antigravity cli`                | `WelcomePages.swift`                                                        |
| 25  | `docs(use): antigravity in accounts, providers and the changelog` | `accounts.md`, `configure-providers.md`, `changelog.md`                     |
| 26  | `docs(develop): the command as a data source, and the fill`       | `data-sources.md`, `add-a-provider.md`, `.agents/doc/architecture.md`       |
| 27  | `docs: the open decision of antigravity`                          | `AGENTS.md`                                                                 |
| 28  | Reconciliation, on a `docs/` branch after the merge               | see below                                                                   |

Each commit leaves `pnpm run check` green; the ones that touch the app or the widget are also built with `xcodebuild`.

## Tests

- **The group** (3, 4): a window's id is `name` without a group, `group/name` with one, `group/name:scope` scoped; a snapshot
  of before decodes with `group` nil and `countsTokens` true; a reported quota with a group makes a window with that group
  and the entry's length; two groups of the same length make two windows, in the order of the quotas; a reading with groups
  draws no ungrouped window; without any, the ungrouped windows as before; a quota of a length the entry has not, with a
  group, is left out; preferences by id keep a grouped window.
- **The fill** (5): the four outcomes carry what they say; a live reading joins the files' reading: the latest observation
  of the same window, group and scope wins, the higher figure at the same time, a window only one side has is kept; a live
  reading with no observation time loses to one with it.
- **The command** (6): the fixture of 2026-12-17 parses into one group, one weekly quota at 10080 minutes with the group's
  name, the fraction turned into a used percentage, the reset time read as UTC; `five_hour`, `5h` and `session` are read as
  300 minutes, an unknown `window` keeps the bucket's name with no length; a bucket without a fraction has no quota; a group
  without buckets is left out; an executable that is missing is `unavailable`; a script that exits 1 saying "API key" is
  `unavailable` with the login's words; a script that exits 1 otherwise is `failed` with its first line; a script that
  sleeps is stopped by the timeout; `agy` is found in the usual places and not when absent; `Signed in as x@y (Google
OAuth).` gives the email, anything else nil.
- **The collector** (7, 8): an entry with no `log` counts no tokens; a live reading's quotas reach the card with their group
  and `quotaUpdatedAt`; an `unavailable` reason is the card's hint when the entry has no quota file, the entry's hint
  otherwise; a `failed` result leaves the last live reading on the card.
- **The store** (9, 10, 11): a file of version 5 is rebuilt with `''` groups and keeps its rows and parts; two groups of the
  same length and reset time are two readings; `readings(provider:)` returns the group; the ingestor records a live reading
  with its group; the stats make a `WindowStats` for each group and length the readings hold, the ungrouped first; the
  verdict counts them all.
- **The surfaces** (12, 13): the command writes "Gemini Models · Weekly" and `group` in the JSON, and no `group` key for an
  ungrouped window; the gauges of a group are its first two windows, none chosen gives the first group, a card without
  groups gives its windows as before, a group that is not on the card gives none.
- **Accounts** (14, 15, 16): the seed holds three entries, in order; the template of the tool is the seed entry and never
  writes `home`; the state folder with `cli.log` is the tool's folder and its email is nil; the scan finds it; a found state
  folder is not a problem when an entry has the tool, whatever its `home`; the banner's words for a tool without a folder.

## Not verified here

The command on a plan with two groups and both windows, the five-hour bucket's word, the API-key login's text, the widget's
group picker and its two-line title on a desktop, the banner on a Mac where `agy` was used and no entry names it, the Login
line of the sheet, the card in the five skins and in the dark appearance. They need the app run on a Mac, and some of them
an account the author does not have.
