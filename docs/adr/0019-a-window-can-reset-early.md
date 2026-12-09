# ADR 0019 — A window can reset early

Status: accepted (2026-12-03); the rule that starts a part is completed by [ADR 0020](./0020-an-early-reset-is-confirmed.md)

## Context

The store keeps one reading for each window: the highest percentage seen, under a key of provider, window length, scope and reset
time ([ADR 0010](./0010-the-usage-store.md)). It rests on a rule written there: a window's percentage does not go down.

On 2026-12-03 Anthropic reset a Claude account's weekly limit in the middle of its week. The reset time stayed the same, the status
line and `/usage` both dropped to a low figure, and the store kept the highest figure from before the reset. The panel was right,
because it draws the current reading; the stats were wrong for that week, and nothing said a reset had happened. A provider that
does this once can do it again, to any window, and the stats exist for the verdict on the plan
([ADR 0010](./0010-the-usage-store.md), the [stats windows](../features/2026-11-09-stats-windows/plan.md)): a week counted by its
highest figure before a reset, or by its figure after one, is not the week the person had.

The [proposal](../features/2026-12-03-early-reset/proposal.md) draws such a week as one block with a line at the level before the
reset.

## Decision

- **A window has parts.** A reading is the highest percentage of one part of a window, and the key of `readings` becomes provider,
  window length, scope, reset time and the start of the part (`started_at`, 0 for the first). The store's schema goes to version 4:
  `readings` is rebuilt with the longer key, and every row there becomes the first part of its window, as it was.
- **A part starts at an early reset.** A reading of a window starts a new part when it was observed after the last observation of
  the window's latest part and its percentage is at least **5 points** under that part's highest. Under 5 points it is the same
  part: two sources of one window can round a point apart. A reading with no time of observation joins the latest part and never
  starts one. A reading observed while an earlier part was open, as a log read again gives, joins that part, so reading the same
  file twice still changes nothing.
- **A closed window is its parts.** Its figure is the highest of its last part: what was used since the last reset. Its use for
  the verdict is the sum of the highests of its parts: a week that used 58% before an early reset and 12% after used 70%. The
  ceiling is reached when that sum reaches 95% (`UsageStats.ceilingUsed`), and what was left, for Move down, is 100 minus the sum,
  never under 0. A window with one part is counted as today.
- **The core says what happened; the views draw it.** `WindowOutcome` carries the parts, and the stats, their labels, the summary
  of a window and the command-line output read them from it. The panel, the widget, the menu bar and the notices read the current
  quota, not the store, and do not change.

This revises the rule of [ADR 0010](./0010-the-usage-store.md) that a window's percentage does not go down: it does not go down
within a part.

## Consequences

- A week with an early reset is one block with the figure after the reset, and its use before is not lost.
- The verdict can say Move up for weeks that only an early reset kept under the ceiling, and no longer says Move down because a reset
  left a week nearly empty.
- The migration cannot split a window already stored, because the time of the drop was not kept: a week reset early before the
  update stays one part, with its highest figure.
- A drop of 5 points or more that is not a reset would start a part: a provider that corrects a figure downwards, or two sources of
  one window that disagree by that much. Not seen so far (seen on 2026-12-09: [ADR 0020](./0020-an-early-reset-is-confirmed.md)).
- Not verified: whether Codex resets early, and whether it keeps the reset time when it does; seen for Claude only, once.
- Another proposed ADR on an unmerged branch (`docs/provider-capabilities-adr`) carries the number 0018, which `main` has used
  since. [ADR 0021](./0021-how-the-facts-get-in.md), when accepted, replaces it and its file is not merged.
