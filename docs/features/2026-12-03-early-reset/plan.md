---
title: Early reset, plan
sidebar_label: Plan
sidebar_position: 3
---

# Early reset, plan

How the [proposal](./proposal.md) is built. The structural decision, a window made of parts in the store, is
[ADR 0019](../../adr/0019-a-window-can-reset-early.md).

## The rules

- **A part starts at an early reset**: a reading of a window, observed after the last observation of its latest part, at least 5
  points under that part's highest. Under 5 points, or with no time of observation, it joins the latest part. A reading observed
  while an earlier part was open joins that part: reading a log again creates nothing.
- **A closed window is its parts**: its figure is the highest of the last part; its use for the verdict is the sum of the highests
  of its parts; it reaches the ceiling when that sum is 95% or more; what was left is 100 minus the sum, never under 0.
- **Approximate** keeps its meaning, on the last part: its last reading was a good while before the window ended.
- **The strip** draws a window with two parts or more as one block: filled to the last part's figure, outlined in `text-primary`,
  a 2px line in `text-primary` with a 1px halo of the panel at the level of the part before, and "88\*" under it where figures are
  written. Its label says both parts. Under the strip, one note for the newest window reset early in the range. With more than two
  parts, the line is the part just before the last; the label names the count ("reset early twice").
- **The summary** of a window adds "reset early once" or "reset early N times" when the range has any.
- **The verdict's second line** says the sum when a window with parts is in the range, in the words of the proposal.
- **The command line** adds "reset early once" (twice, N times) to a window's line, and `resetEarly`, a count, to each window of
  `stats --json`. It prints no figure of a single window, so there is none to change (built so: the plan first said a figure).
- **The 5 hours** take the same rules in the core. Their day columns draw a block per window, so a window with parts is one block,
  outlined and labelled like the weekly, without the line: at 8 points tall it has no room for one (built so).
- **What's new** gets an entry for the version that brings it, 0.19.0 (added on Fabio's word, 2026-12-03).
- **The welcome wizard** does not change: its stats and suggestion pages explain the strips and the four words, and an early reset is
  a rare case that the stats explain where it happens.

## Where each thing goes

| Layer | Folder                       | What                                                                                           |
| :---- | :--------------------------- | :--------------------------------------------------------------------------------------------- |
| Core  | `Sources/TokenMeterCore/`    | `UsageStore`: schema 4, parts, the rule that starts one; `UsageStats`: outcomes of parts       |
| Core  | `Sources/TokenMeterCore/`    | `CommandOutput`: the figure and "reset early"                                                  |
| Tests | `Tests/TokenMeterCoreTests/` | `UsageStoreTests`, `UsageStatsTests`, `CommandOutputTests`                                     |
| App   | `App/TokenMeter/`            | `StatsStrips`: the block, its line, its figure, its label; `StatsView`: summary, verdict, note |

The panel, the widget, the menu bar and the notices read the current quota and are not touched.

## Commits

| #   | Commit                                                    | Files                                                              |
| :-- | :-------------------------------------------------------- | :----------------------------------------------------------------- |
| 1   | `docs(features): early reset, in design`                  | the folder's index, its category, `proposal.md`                    |
| 2   | `docs(features): the early reset's picture and row`       | `proposal-early-reset.png`, the features table                     |
| 3   | `docs(adr): a window can reset early`                     | ADR 0019                                                           |
| 4   | `docs(features): plan the early reset`                    | `plan.md`                                                          |
| 5   | `feat(core): a window's readings have parts`              | `UsageStore.swift`, `UsageStoreTests.swift`                        |
| 6   | `feat(core): a closed window counts the use of its parts` | `UsageStats.swift`, `UsageStatsTests.swift`                        |
| 7   | `feat(core): the command line says an early reset`        | `CommandOutput.swift`, `CommandOutputTests.swift`                  |
| 8   | `feat(app): the strip draws an early reset`               | `StatsStrips.swift`                                                |
| 9   | `feat(app): the verdict says an early reset`              | `StatsView.swift`                                                  |
| 10  | `feat(core): what's new says the early reset`             | `WhatsNew.swift`                                                   |
| 11  | `docs(use): the stats and an early reset`                 | `docs/use/stats.md`, `docs/develop/data-sources.md`, the changelog |
| 12  | Reconciliation, on a `docs/` branch after the merge       | see below                                                          |

## Tests

- **The store.** A lower reading by 5 points or more, observed later, starts a part; by 4, or observed earlier, or with no time,
  it does not. A second early reset starts a third part. The same readings upserted twice give the same rows. A file of schema 3
  opens as schema 4 with every row a first part and its figures unchanged; a file of schema 4 opens as it is.
- **The stats.** A window with one part counts as today. With parts: the figure is the last part's, the use is the sum, the
  ceiling is reached from a sum of 95, what was left is never under 0, and approximate follows the last part. A week saved by an
  early reset can make Move up; a week left nearly empty by one no longer makes Move down.
- **The command line.** "reset early once" in the text and `resetEarly` in the JSON.

Gate: `pnpm run check` at each commit, which builds the app and the widget, unsigned.

## Not verified here

The strip on screen, the label on pointing and the line over each colour of fill, in both appearances and the five skins: they
need the app built and run (`./scripts/preview.sh`). The app's strip draws the line in the skin's text colour with a halo of the
panel's colour (the window background in System), not checked against the render of the proposal. Whether Codex resets early: seen for Claude only, once. A week reset early
before the update stays as it was stored, with its highest figure: the time of the drop was not kept.

## Reconciliation

After Fabio approves the preview and the branch is merged with a merge commit: on a `docs/` branch, `design-export` of the stats
artboards of the Views canvas and the Design System's rule on the stats (a window reset early, its block, line, figure and note),
the overview's status to _implemented_, the row moved to _Implemented_ with its date, and the offer to delete the proposal canvas.
