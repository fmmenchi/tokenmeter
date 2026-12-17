---
title: Antigravity
sidebar_label: Overview
sidebar_position: 1
date: 2026-12-16
---

# Antigravity

Google Antigravity as a provider: a card for the login of the Antigravity CLI, with a section for each group of models and
that group's windows under it.

|        |                                               |
| :----- | :-------------------------------------------- |
| Date   | 2026-12-16                                    |
| Status | implemented, merged into `main` on 2026-12-17 |

## Intent

Antigravity (Google's agentic IDE, its desktop app and its command line, `agy`) sells a plan with limits like the ones the
app already draws: a five-hour window and a weekly one, each with what is left and when it resets. The limits are not in a
file on the Mac: the command `agy usage --json` asks Google's backend and prints them, grouped by family of models, each
group with its own windows. The card draws what the command says, for the account signed in to the command line, and the
same surfaces as Claude and ChatGPT follow where the facts are the same: the panel, the menu bar, the widget, the
notifications, the stats and Accounts.

Two things the other providers have are missing here, and the design says so instead of inventing them: no plan is
reported, so the card has no plan chip, and no tokens are counted, so the detail line and the stats say the quota alone.

## The nucleus

| Part                | Page                                                                           | Status                                      |
| :------------------ | :----------------------------------------------------------------------------- | :------------------------------------------ |
| Proposal            | [Proposal](./proposal.md)                                                      | chosen: one card, a section per group       |
| Implementation plan | [Plan](./plan.md)                                                              | approved with the ADR, 2026-12-17           |
| Decisions           | [ADR 0022](../../adr/0022-a-quota-from-a-command-and-the-group-of-a-window.md) | accepted 2026-12-17; builds ADR 0021's fill |

## Related

- [Accounts](../2026-11-03-accounts/index.md): the Antigravity entry is an account without a folder, the login of `agy`
- [Provider widget](../2026-11-28-provider-widget/index.md): the widget shows one group of the card, chosen with Edit
- [Quota in the menu bar](../2026-11-17-menu-bar-quota/index.md): the card's figure is the lowest among its groups
- [Notifications](../2026-11-02-notifications/index.md): a notice names the group with the window
- [ADR 0021](../../adr/0021-how-the-facts-get-in.md), proposed: the command is a fill of a provider, the first that returns a reading
