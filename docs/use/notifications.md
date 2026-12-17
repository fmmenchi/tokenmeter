---
title: Notifications
sidebar_label: Notifications
sidebar_position: 8.5
---

# Notifications

tokenmeter can tell you with a notification when a window is running out, or when a week is ending with most of it unused, so you do not have to open the panel to find out. They
are **off** until you turn them on.

## The four notices

Turn each on by itself, in the tab **Notifications** of Settings:

| Notice                            | It comes when                                                                                                                                                   |
| :-------------------------------- | :-------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Almost out**                    | Under 10% of a window is left.                                                                                                                                  |
| **Running low**                   | Under 30% of a window is left.                                                                                                                                  |
| **Will run out before the reset** | At the pace you have used it, the quota will not last until the window resets.                                                                                  |
| **Plenty left near the reset**    | The weekly window has 50% or more left with under 2 days before it resets: the rest of the week would go unused. The 5 hours and a model's limit never send it. |

A notification has the provider and the window as its title and one line under it: `Claude · Weekly`, then
`9% left · resets in 2d 6h`; with [Show on the bars](./bars.md#left-or-used) on Used it is `91% used · resets in 2d 6h`. What makes a notice due is the same in both readings: under 10% and under 30% left, 50% left or more. **Plenty left near the reset** ends with `most of the week is still unused`. For a model's limit the title ends with the model: `Claude · Weekly · Fable`. For a window of a group of models, as Antigravity's are, the group is in the title: `Antigravity · Gemini Models · Weekly` ([Accounts](./accounts.md)).

## What it does and does not do

- **Once for each window and each reset.** A window that was told is not told again until it resets and a new one begins.
- **One at a time for a window.** If several are due at once, you get the most urgent: from 50% to 8% it says "almost out" once, not
  three times.
- **Only the windows you show.** A provider or a window you turned off in [Settings](./configure-providers.md) does not notify.
- **Only a recent reading.** A figure the panel marks with `~` because it is old does not notify: it may already have changed.
- **Turning one on at 25% tells it at once**, because it is true and still due.
- It needs the app to be running, and it is as late as the quota is: the app looks every minute and reads Claude's quota every 15
  minutes ([Reading the bars](./bars.md)).
- Nothing leaves your Mac for this, and nothing is asked of anyone.

## Permission

The first time you turn a notice on, macOS asks whether tokenmeter may send notifications. If you said no, or turned them off later
in System Settings, Settings says so and has a button **Open System Settings**; the switches are dimmed until you allow them.

## Not tried yet

How a click on the notification behaves, how Focus modes treat it, and the exact page that the button opens in System Settings are
not verified.

## Related

- [Reading the bars](./bars.md)
- [Settings: choose the providers and windows](./configure-providers.md)
- [Changelog](./changelog.md)
