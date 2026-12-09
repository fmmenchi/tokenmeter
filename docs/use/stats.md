---
title: Reading the Stats
sidebar_label: Stats
sidebar_position: 7
---

# Reading the Stats

What the stats view of the panel says, and what it leaves out on purpose.

## Open it

![The stats view of the panel: a range control, the first card open with its verdict, the 5-hour and the weekly strips and a ring of the models, and the second card closed to a line](../assets/stats.png)

The row of icons at the bottom of the panel has a chart. Click it and the panel shows the stats instead of the current
quota; the icon becomes a gauge, and a click on it takes you back. The panel always opens on the current quota, and the stats are one click away.

## The range

The control at the top picks how far back the stats look: **1 month**, **3 months**, **1 year** or **Lifetime**, which is
everything the app has kept. It changes the tokens by model, how many windows are counted and how many blocks the weekly strip has
(14 for a month or 3 months, one under each day of the 5 hours, 52 for a year, as many as fit and at least 14 for everything); the 5-hour strip is always the last 14 days.

## A card for each provider, closed or open

Each provider that is on has a card, in the order of Settings. **One card is open at a time**, so the panel keeps a height that
fits the screen: the first one until you choose, then the one you opened last, which the panel remembers. Open, a card has the
verdict, the windows that ended as strips and the models as a ring; closed, one line for each window (what the app saw) and one for the models.
**A click anywhere on a card opens it and closes the one that was open**, and a click on the open one closes it. **All providers** is a
card of its own, and counts as one of them: open, the models under their provider, indented, against one total; closed, a bar.

### The verdict

A word at the top of an open card, from percentages only. It counts the 5-hour windows as well as the weekly ones: a window length
counts once it has ended **4 times** in the range, or **12 times** for a window shorter than a day. A window **reached the ceiling**
when the app saw it at **95% used** or more: a reading is a sample, and at 95% the plan is already rationed.

| Word          | When                                                                                                                                                                  |
| :------------ | :-------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Wait**      | No window length has ended enough times in the range. Claude's weekly quota is kept from the day the app first ran this version, so it says Wait for the first weeks. |
| **Move up**   | The ceiling was reached at least twice, and in at least 15% of the windows, of a length that counts. It names the window that went there most often.                  |
| **Stay**      | The ceiling was reached, but not often enough for Move up, or the readings were not complete enough to say more, or the lowest margin was under 60% left.             |
| **Move down** | The ceiling was never reached, every reading was seen near the end of its window and the lowest margin was 60% left or more.                                          |

Move up says the ceiling is reached often. It does not say which plan to take, because the size of the other plans is not known, and
it never looks at tokens. The counts, the 95%, the 15% and the 60% are a choice and not a measurement.

A provider can **reset a window early**, before its time: the reset time stays and the percentage drops. The app keeps that window
as one block in two parts, before and after the reset, and the verdict counts what was used in both, added up: a week that used 58%
before an early reset and 12% after used 70%, and it reaches the ceiling when that sum is 95% or more. Without the reset the plan
would have stopped you there, and read by the part after the reset alone the week would look nearly unused. The verdict says so in
one more line. A drop of less than 5 points is not a reset: two sources of one window can round a point apart. Nor is a drop that
comes back within the hour: a Claude session that was idle can send an old figure again, and the next reading puts the window
back as it was.

When the weekly limit is not known yet, as Claude's is before the first reply of a session, a notice under the verdict says so: the
verdict is drawn from the 5 hours alone and may change when the weekly figure arrives.

### What an open card lists

Each provider that is on has a card, in the order of Settings. For each window the plan has, a line and a strip of blocks, with time
running from left to right:

| What you see                                                         | Meaning                                                                                                                                                                                                                                                       |
| :------------------------------------------------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| The **5 hours** strip                                                | The last 14 days, one column for each day with a block for each window that ended in it, the oldest at the bottom. A day with no window is a thin line.                                                                                                       |
| The **weekly** strip                                                 | One block for each week of the range and never fewer than 14, as tall as the 5 hours and each under a day of it, filled as a bar is. A dashed block is a week the app did not see: nothing is made up for the gap.                                            |
| The colour of a block                                                | The colour a bar of what was left would have: green when there was plenty, orange under 40% and red under 15%. A window that reached the ceiling keeps a sliver when the bar would be empty.                                                                  |
| A block at half strength                                             | The last reading was a good while before the window ended, so it may have ended with less.                                                                                                                                                                    |
| The figures under the weekly                                         | What was left in each week, or used with [Show on the bars](./bars.md#left-or-used) on Used, under its block: the number alone, `~79` for a week read early and `–` for one the app did not see. Over 14 weeks there is no room, so point at a block instead. |
| The label of a block                                                 | Point at a block and its date and **at most** what was left, the highest use the app saw in it, appear at once above it: `Nov 5, 3:00 PM · 0% left`, or `100% used` on Used. A window read early ends in `(approx)`.                                          |
| `reached 95% 1 of 4 · last Oct 27`                                   | In how many of the windows in the strip the ceiling was reached (95% used or more), and when it last was.                                                                                                                                                     |
| `never reached 95% in 4`                                             | The windows the app saw, none of which went to 95%.                                                                                                                                                                                                           |
| A block outlined, with a line across it and `*` under it             | A window that reset early: filled to what was left since the reset, the line where it stood before. Its label says when it reset and what was left before; the note under the strip says it for the newest one.                                               |
| `· reset early once`                                                 | How many windows of the strip reset early.                                                                                                                                                                                                                    |
| `The quota is kept since Nov 2, 2026, the tokens since Jul 10, 2026` | The tokens come from logs that go back months; the quota only from the first time the app read it. A dashed block before that date says so in its label: nobody could have seen that window.                                                                  |
| `not observed`                                                       | The app saw no window of that length end. Nothing is made up for the gap.                                                                                                                                                                                     |

Every block has a label for VoiceOver with the same text as the one that appears when you point at it.

## Tokens by model

As a ring, the **first three models** by tokens, input plus output, with the rest as one slice. Hover a row for the count.
**N more models…** opens the rest, and what is under 2% is added into **Other**. Versions of a model add up
(`fable-5` and `fable-5-1` are Fable) and a name with no rule shows as it is; the rules are `usage.families` in
`providers.json` ([format](./configure-providers.md)). A provider whose log does not name the model says so.

## The cost

Next to each model's tokens the stats write what they would cost at the provider's **API list prices**, cache writes and reads
included, and under the list the total for the range: `≈ $1,240`. A closed card ends its line with the total. It is an estimate of
the same use billed by the token: a plan is not billed this way, so it is not what you pay. The prices are a list in the app, dated
([ADR 0016](../adr/0016-cost-at-api-list-prices.md)); a model it does not name shows `–` (today `codex-auto-review`). Claude Code's cache writes are priced as one-hour writes, and a long prompt (Haiku 5.5 over 100K tokens, OpenAI over 272K) at its higher rates.

## What it does not say

- **No estimate.** There is no size of a plan in tokens, no forecast and no verdict: they would rest on a ratio between tokens
  and the percentage that does not hold, because the percentage is the account's and the tokens are one Mac's.
- **The tokens are only those this Mac counted.** Use on another computer, on the web or in the phone is not in them. Claude's
  quota includes that use; the status line writes its current weekly figure while Claude Code runs. A model's limit is updated
  when Claude Code runs `/usage`, which the app asks for in the background every 15 minutes.
- **A window the app did not see is not drawn.** The quota of a window can only be written down while it is seen: Claude's
  history starts the day the app first ran this version, and ChatGPT's from what the Codex logs still hold.

## Where it keeps what it saw

In `~/Library/Application Support/TokenMeter/usage.sqlite`, a small file made by the app. Quit the app and delete it to start
again: the tokens and the models come back from the logs as far as they go, the quota readings do not.

The first time the app runs this version it reads every log the CLIs still keep. On the author's Mac that was 1,304 files,
7.4 GB, and took about a minute and a half off the main thread; after that it reads only what is new. Meanwhile the stats draw their
cards empty, in grey, under the line "Reading what the logs still hold. It takes a minute or two, once." After a restart they show
what is kept at once, and add what is new when it has been read.

## Related

- [Reading the Bars](./bars.md)
- [Configure Providers](./configure-providers.md)
- [Data sources](../develop/data-sources.md)
- [Usage stats, the feature](../features/2026-11-02-usage-stats/index.md)
