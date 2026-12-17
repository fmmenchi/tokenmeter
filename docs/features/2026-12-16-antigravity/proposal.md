---
title: Antigravity, proposal
sidebar_label: Proposal
sidebar_position: 2
---

# Antigravity, proposal

The design that was chosen: one card for the Antigravity login, with a section for each group of models. It was drawn as a
canvas in Claude, which is deleted once the feature is implemented; this page is what stays. The pictures are the artboards
of the canvas rendered from their files, in the System skin, light. **Every number, name and email is a sample.**

## Why

The Antigravity CLI, `agy`, answers `agy usage --json` with what is left of each limit of the signed-in account, grouped by
family of models ("Gemini models", "Claude and GPT models"): each group has its own five-hour and weekly windows, a fraction
left and a reset time. The structure of that answer is not documented, and this is what was seen in version 1.5.32 and read
in Google's pages: the windows are five hours and weekly; Free and AI Plus have the weekly alone, Pro and Ultra both; a
bucket may be "a percentage or a count"; the command is not available with a Gemini API key login; with no network it
fails and prints nothing, so there is no cache to read. It reports no plan and counts no tokens.

The groups are the knot. The app draws one bar per window of an account; here an account has two windows of the same
length, one per group. Three ways were drawn, one was chosen.

## The card

![The panel with three cards: Claude, ChatGPT and Antigravity; the Antigravity card has a header "Gemini models" with 5 hours and Weekly under it, a divider, then "Claude and GPT models" with its own 5 hours and Weekly; no plan chip; the detail lines say only the reset](./proposal-panel.png)

- **One card for the login**, titled with the entry's title ("Antigravity"), as every account is one card.
- **A section for each group**: the group's name as it comes from the command, not translated, in the caption weight and
  the secondary colour, and the group's windows under it, each the same row as everywhere: label, figure, bar, pace mark,
  detail line. A thin divider separates the sections.
- **No plan chip**: the command does not say the plan.
- **The detail line without tokens**: "resets in 4d 11h", the form the other cards use without its "N tokens ·" part. Not a
  fifth form: the same line with a part left out, because nothing is counted.
- **The age line** reads as today: "Antigravity quota from 2 minutes ago".

## The menu bar, the stats, one group

![Left, the stats view: the Antigravity card lists each group's windows under the group's name, and says that no tokens are counted; top right, the menu bar with three figures, the third the lowest among the Antigravity groups; bottom right, a plan with one group, the weekly window alone under its header](./proposal-stats-and-menu-bar.png)

- **The menu bar** writes one figure for the card, as for the others: the lowest among its groups' windows. The crowded
  rule (more than three cards, one figure) does not change.
- **The stats** repeat the sections: the group's name, then its windows with the usual verdict ("reached 95% 1 of 2 · last
  Dec 8"). The card's last line says "No tokens are counted: the Antigravity CLI keeps no readable log." The "All providers"
  card leaves it out of the share of tokens and says so.
- **A plan with one group** (Free, AI Plus) is the same card with one section and the weekly alone: the header stays, so the
  card reads the same when a second group appears.

## The widget

![Three widgets of the Antigravity card: a small one with the title on one line, cut; a small one with "Antigravity" and "Gemini models" on two lines; a medium one with the gauges of 5 hours and Weekly](./proposal-widget.png)

A widget shows one group of the card: Edit chooses the account, then the group. The title takes two lines in the small
size, the account above the group, because one line cuts the group's name; the medium size has room for one line. Two
gauges, as for every card, the reset under each.

## Accounts

![Left, Settings › Accounts with a fourth row "Antigravity", the email of the login and the chip "Antigravity CLI"; middle, the Add an account sheet with a third tool, Antigravity CLI, and a Login line instead of the folder; right, the banner that offers to add the login as an entry](./proposal-accounts.png)

- **An entry without a folder.** The entry follows the login of `agy` on this Mac: there is one, and switching it is done
  with `agy logout` and `agy login`, after which the card follows. The row shows the title, the email the command reports
  ("Signed in as … (Google OAuth)") and the chip "Antigravity CLI"; the path of `agy` shows on hover, where the folder would.
- **The sheet** has a third tool. The folder row is replaced by a Login line that says what was found: the version of
  `agy`, where, and who is signed in. Title as today.
- **An existing install** gets the banner of ADR 0014 for a folder nobody named: "The Antigravity CLI is not in
  providers.json", with Add it, Dismiss and Learn more. Add it writes the entry; the card appears. A new install is seeded
  with the entry.

## States

![The Antigravity card in six states: not installed or not signed in; signed in with an API key; the command failed, the old reading kept with "~"; a window exhausted; a bucket that counts, as "120 left" with no bar; a window of an unknown length, "Daily limit", with no mark](./proposal-states.png)

| State                             | What the card does                                                                                             |
| :-------------------------------- | :------------------------------------------------------------------------------------------------------------- |
| `agy` not installed or signed out | the windows unknown, and the hint where the age line would be: "install the Antigravity CLI (agy) and sign in" |
| Signed in with a Gemini API key   | the same, with "not available with a Gemini API key login"                                                     |
| The command failed or timed out   | the last reading stays, old: "~" before the figure, "quota may be lower", the age from the command's time      |
| A window exhausted                | as the other cards: "0% left", "quota exhausted · resets in 1h 12m"                                            |
| A bucket with a count             | the amount as text, "120 left", no bar, no mark, no notice (documented, never seen)                            |
| A window of an unknown length     | its own name from the command, "Daily limit", a bar, no pace mark                                              |
| A bucket with no valid fraction   | "unknown", never 0%                                                                                            |

## Notifications

A notice names the group with the window: "Antigravity · Gemini models · Weekly", "9% left · resets in 2d 6h". Same rule,
one per window and reset, no new kind.

## Decisions taken in the design

- **One card with sections, not one card per group.** A card per group (variant B) would have left the store, the stats,
  the widget and the menu bar untouched, at the cost of an entry that is several cards and a placeholder card before the
  first reading. It was drawn and not chosen: an account is one card, as for every other provider.
- **Not one bar with the groups as model lines** (variant C): the bar would have been a figure derived by the app, the
  minimum of the groups, which ADR 0002 forbids.
- **The group's name as the command gives it.** Translating or shortening it would guess at Google's names.
- **Nothing invented where the command is silent**: no plan chip, no token counts, no estimate of a cache.

## What is open, for the plan

- **The cadence of the command in the background**: a reading is old after ten minutes; at fifteen minutes, the figure
  shows "~" five minutes of every fifteen. Ten minutes is the candidate.
- **The identity of the account**: the email comes from `agy login --status`, whose text is not documented. Read when
  Accounts or the sheet shows it, or at each reading?
- **The detection of an existing install** without running a command: the executable and `~/.gemini/antigravity-cli/`.
- **The spelling of the five-hour bucket**: only `weekly` was seen on a plan with one window.
- **Where the rule of a reading held in memory is written**: this feature's ADR or ADR 0021, which leaves it to the first
  fill that returns a reading. This is that fill.
