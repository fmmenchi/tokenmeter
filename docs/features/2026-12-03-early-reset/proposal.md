---
title: Early reset, proposal
sidebar_label: Proposal
sidebar_position: 2
---

# Early reset, proposal

The design that was chosen, B: the week of an early reset stays one block, with the figure after the reset and a line where the week
stood before it. It was drawn as a canvas in Claude, which is deleted once the feature is implemented; this page is what stays. The
picture is a render of the proposal's markup with the Design System's tokens, not of the built app. **Every number is a sample.**

## Why

A provider can reset a window before its time: the reset time stays, the percentage drops. Today the stats keep the highest figure
of the window, so the week shows what was left before the reset, and nothing says a reset happened. The verdict then reads a week
that is not the one the person had.

## The stats card

![The stats card of a Claude account, light and dark: the weekly strip ends with a block marked 88*, outlined, with a 2px line at 42%; above it the label "Dec 1 · 88% left, Reset early Dec 3 · 42% left before it"; the verdict's second line says the week had an early reset, 58% used before and 12% after, 70% in all](./proposal-early-reset.png)

- **One block for the week**, as every week. It is filled to the figure after the reset, outlined in `text-primary` like a block
  under the pointer, and carries a **line at the level before the reset**: 2px in `text-primary`, with a 1px halo of
  `surface-widget` so it cuts through the fill in every colour.
- **The figure** under the block is the one after the reset, with `*`: "88\*".
- **The label** on pointing, and for VoiceOver: "Dec 1 · 88% left", then "Reset early Dec 3 · 42% left before it".
- **A note under the strip** says the same in one line: "\* Reset early on Dec 3. The week counts from there; 42% was left before
  it."
- **The summary** of the window counts the resets: "never reached 95% in 10 · reset early once".
- **The verdict** counts a week with an early reset by its use before and after, added up, and its second line says so when such a
  week is in the range: "The week of Dec 1 had an early reset: 58% used before it and 12% after, 70% in all."

## The rules

- A window is reset early when, with the same reset time, a reading seen later is at least 5 points lower than the highest of the
  window so far. Two sources rounding a point apart are not a reset.
- The 5 hours follow the same rule. A 5-hour window that resets early becomes two blocks in its day, one for each part; nothing new
  is drawn for them.
- No new token and no new icon: the mark is a typed `*`, the line uses `text-primary` and `surface-widget`.

## Not part of it

- The current quota (the panel's bars, the widget, the menu bar): it already reads the figure after the reset.
- The notices: an early reset sends none.
- The skins: the block, its outline and its line take the skin's colours like any block; the proposal was drawn in System only.

## What was left out

Variant A split the block in two halves, before and after. At 14 blocks a half is about 8 points wide; at a year, two or three. It
read like B at the size of the strip, and B keeps one shape per week.
