---
title: Early reset
sidebar_label: Overview
sidebar_position: 1
date: 2026-12-03
---

# Early reset

A provider can reset a window before its time. The stats see it, keep the week as two readings, before and after, and the
verdict on the plan counts the use of both.

|        |                                            |
| :----- | :----------------------------------------- |
| Date   | 2026-12-03                                 |
| Status | in build: plan approved, ADR 0019 accepted |

## Intent

On 2026-12-03 Anthropic reset the weekly limit of a Claude account in the middle of its week. The reset time stayed the same, and
the percentage dropped. The store keeps the highest percentage of a window, because a percentage was taken never to go down
([ADR 0010](../../adr/0010-the-usage-store.md)), so the week kept the figure from before the reset and nothing said a reset had
happened.

Following the resets is for the verdict: whether to move to another plan or keep the one there is. A week with an early reset
used what it used before the reset plus what it used after. Counted that way, the week says how much the person needed, which
is what the verdict is about.

## The nucleus

| Part                | Page                                                   | Status                          |
| :------------------ | :----------------------------------------------------- | :------------------------------ |
| Proposal            | [Proposal](./proposal.md)                              | chosen: B, one block and a line |
| Implementation plan | [Plan](./plan.md)                                      | approved                        |
| Decisions           | [ADR 0019](../../adr/0019-a-window-can-reset-early.md) | accepted                        |

## Related

- [Stats windows](../2026-11-09-stats-windows/index.md): the strips and the verdict this feature changes
- [Usage stats](../2026-11-02-usage-stats/index.md): the store of readings
