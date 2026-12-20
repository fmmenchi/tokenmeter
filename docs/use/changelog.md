---
title: Changelog
sidebar_label: Changelog
sidebar_position: 10
---

# Changelog

What changed in each version, newest first. The update window shows the notes of the version it offers, taken from this page, and links here for the rest.

## 0.20.1 {#v0-20-1}

Released on 2026-12-20.

- **The seasonal icon appears on every main bar with a pace mark.** During Halloween, Christmas and Easter it takes the tick's place at the same position, including when the quota is predicted to run out before its reset. Pointing at the bar still shows the prediction ([Seasonal easter eggs](./seasonal-easter-eggs.md)).

## 0.20.0 {#v0-20-0}

Released on 2026-12-17.

- **Antigravity has a card.** The quota of the Antigravity CLI, read from `agy usage --json` every ten minutes and on refresh: a
  section for each group of models, each with its 5 hours and its Weekly, the detail line without tokens because the CLI counts
  none. Settings › Accounts lists the login and adds it to an existing install; a new one is seeded with the entry. The stats
  keep each group's windows, a notice names the group, the command line labels a window with it, and the widget shows one group,
  chosen with Edit ([Accounts](./accounts.md), [Data sources](../develop/data-sources.md)).

## 0.19.1 {#v0-19-1}

Released on 2026-12-09.

- **The Weekly no longer falls back to an old figure.** With several Claude sessions open, one that was idle, or resumed and not yet answered, sent its old limits again and replaced the figure of the session at work: the Weekly could read 30% while `/usage` said 37%. The status line now lets a session replace another's figure only after a new answer of its own ([Enable the Claude Quota](./enable-claude-quota.md)).
- **An old figure is no longer counted as an early reset.** Since 0.19.0 each of those drops became a part of the week in the stats, and the suggestion added them up. A drop that comes back within the hour is now not a reset, and the weeks already kept are put back together at the first launch; a real early reset stays ([Reading the Stats](./stats.md#the-verdict)).

## 0.19.0 {#v0-19-0}

Released on 2026-12-03.

- **Early resets in the stats.** When a provider resets a window before its time, the stats keep it as one block, filled to what was left since the reset, with a line where it stood before and `*` under its figure. The suggestion counts what the window used before and after, added up, so a reset no longer hides a week that reached the ceiling, nor makes a full week look empty ([Reading the Stats](./stats.md#the-verdict)).
- **The Weekly no longer goes blank when a Claude session starts.** A session that had not answered yet sent the status line no limits, and it wiped the reading of the others: the Weekly said "unknown" until another session answered. The status line now keeps the last reading that had limits ([Enable the Claude Quota](./enable-claude-quota.md)).

## 0.18.0 {#v0-18-0}

Released on 2026-11-28.

- **A widget for each account.** The widget shows one account, chosen with Edit on the widget, instead of every card one under the other, which did not fit. Its windows are two gauges, a model's own limit is a thin ring inside its window, and the skin's colours and typeface apply. A widget already on the desktop shows the first card until you choose. The welcome has a page about it ([Add the Widget](./add-the-widget.md)).

## 0.17.0 {#v0-17-0}

Released on 2026-11-18.

- **The quota in the menu bar.** Beside the gauge, a figure for each card of the panel, in the same order: the window with the least left, read as left or used as the bars are. `~` marks a reading older than 10 minutes, `—` a card with no figure yet; with more than three cards, only the lowest is shown. It is on at first, and Settings › General turns it off ([What it does](./what-it-does.md#what-you-see)).

## 0.16.0 {#v0-16-0}

Released on 2026-11-16.

- **A command for Terminal.** `tokenmeter` prints the quota the app last read, and `tokenmeter stats` the suggestion, the windows, the tokens and their cost; `--json` gives the same to a script. It is inside the app and updates with it; Settings › General copies the line that puts it on your PATH ([Command line](./command-line.md)).
- **What's new after an update.** When an update brings new features, a card at the top of the panel says how many since the version you had and opens their list. Only features: the fixes stay here, in the changelog ([Updates](./updates.md)).

## 0.15.1 {#v0-15-1}

Released on 2026-11-16.

- **The cost is read from the providers' price pages.** The list of 0.15.0 came from an older table and priced some cache reads too high. Claude Code's cache writes now count as the one-hour writes they are, a long prompt pays its higher rates (Haiku 5.5 over 100K tokens, OpenAI over 272K), and ChatGPT's models have a price, except `codex-auto-review`, which OpenAI does not list ([Stats](./stats.md#the-cost)).
- **The cost column no longer squeezes the list of models**: the names, the tokens and the figures are written whole.

## 0.15.0 {#v0-15-0}

Released on 2026-11-16.

- **A week ending mostly unused is said.** In the last 2 days of a week that still has 50% or more, the Weekly bar has a line under it, `Most of the week is still unused`, and a fourth notice, **Plenty left near the reset**, can tell it once ([Notifications](./notifications.md)).
- **The stats show a cost in dollars.** Next to each model's tokens, what they would cost at the provider's API list prices, cache included, and the total for the range: `≈ $1,240`. It is an estimate of the same use billed by the token, not what a plan costs; ChatGPT's models have no price yet ([Stats](./stats.md#the-cost)).

## 0.14.0 {#v0-14-0}

Released on 2026-11-16.

- **Empty cards in place of a spinner.** Before its first reading the panel draws its cards empty, in the grey of the skin and with the skin's own bars, pulsing slowly; the stats do the same while the history opens and while the logs are read the first time, under the line that says it takes a minute or two. No figure is shown until it is read, and with Reduce Motion the cards stand still ([Stats](./stats.md)).

## 0.13.1 {#v0-13-1}

Released on 2026-11-15.

- **The stats show at once after a restart.** The history already kept is drawn straight away, and what is new in the logs is added when it has been read. Only the very first time, with nothing kept yet, the stats say they are reading the logs.
- **The weekly figures are readable again.** The figures under the weekly blocks were drawn at their smallest size, even when they fitted; they are now as large as the dates under the strip.

## 0.13.0 {#v0-13-0}

Released on 2026-11-11.

- **The weekly strip lines up under the 5 hours.** It is as tall as the 5-hour strip and never has fewer than 14 blocks, one under each day: 14 for a month or 3 months, 52 for a year, as many as fit for everything ([Stats](./stats.md)). Up to 14 blocks, each has its figure under it, the number alone; the count above the strip still follows the range.

## 0.12.0 {#v0-12-0}

Released on 2026-11-11.

- **A window counts as the ceiling from 95% used.** At 95% the plan is already rationed, and a reading is a sample, so the window most likely went higher. A week seen at 99% no longer reads as never at the ceiling, and **Move up** can be said without a window at exactly 100%. The stats now say `reached 95%` in place of `hit the ceiling` ([Stats](./stats.md)).
- **The weekly strip writes its figures under the blocks**: with `%` up to 4 weeks, the number alone up to 13, `~` for a week read early and `–` for one the app did not see.
- **A block shows its date and figure at once.** Pointing at a block of a strip opens a label of the app's own just above it, in place of the system's tooltip, which came late; a window read early ends in `(approx)`.

## 0.11.3 {#v0-11-3}

Released on 2026-11-10.

- **Documentation and design copies reconciled.** Accounts is marked implemented; the data-source rule states that tokenmeter reads local files and the Claude status line without calling provider usage endpoints itself. The panel and widget artboards now use the current stale-quota wording. App behavior is unchanged.

## 0.11.2 {#v0-11-2}

Released on 2026-11-10.

- **A model's limit renews with its weekly window.** A limit for one model that was exhausted, such as Fable at 100%, stayed at 100% after the weekly had started again, until **Open /usage** was used: nothing had replaced its last reading. The limit is part of the weekly and resets with it, so once the weekly is reported with its new reset the model's line reads as reset too.

- **Model limits refresh on their own again.** Every 15 minutes and when you click refresh, tokenmeter asks Claude Code to run its own `/usage` in the background, as it did before 0.10.2: a newer Claude Code writes the limits again. It is never run twice in a minute, and a run that changes nothing says nothing. **Open /usage** stays, for when the background run cannot.

- **Open /usage no longer starts Claude Code's first-run setup.** For the default account it named Claude Code's own folder, which made Claude Code read another file, with no login and no settings, and ask to set itself up again. The default account now runs Claude Code exactly as a terminal would, in the background and from the button.

## 0.11.1 {#v0-11-1}

Released on 2026-11-10.

- **The stats say since when the quota is kept.** The tokens come from logs that go back months, but the quota is recorded only from the first time the app read it, so a card could say `Kept since Jul 10` over a weekly strip that began on Nov 2. The line under the card now names both dates, and a dashed block before the quota began says in its tooltip that nobody could have seen that window ([Stats](./stats.md)).

## 0.11.0 {#v0-11-0}

Released on 2026-11-09.

- **The stats draw every window as a strip of blocks**, with time running from left to right: the 5 hours over the last 14 days, a column for each day with a block for each window, and the weekly as one block for each week of the range, filled as a bar is. A dashed block is a window the app did not see. Point at a block for its date and its figure, in the reading chosen with **Show on the bars** ([Stats](./stats.md)).
- **The 5-hour windows count in the verdict.** A window shorter than a day looks at the last 14 days and needs 12 of them before it counts.
- **The verdict can say Move up**: the ceiling was reached at least twice and in at least 15% of the windows. It says the plan is tight; it does not say which plan to take.
- **A notice says when the weekly limit is not known yet**, and that the verdict is then drawn from the 5 hours alone.
- **The welcome's pages on the stats and on the suggestion** describe the strips and the four words ([The welcome](./welcome.md)).

## 0.10.2 {#v0-10-2}

Released on 2026-11-08.

- **Claude model limits have an explicit refresh action.** Open `/usage` from the Claude card to launch Claude Code's interactive Usage screen in that account. The card shows when model limits were last read. Refresh still reads the latest saved quota, without reporting a failed background `/usage` request.

## 0.10.1 {#v0-10-1}

Released on 2026-11-08.

- **An exhausted quota stays exhausted until a new reading arrives.** Its last reported percentage and reset time remain visible after the expected reset; the panel and widget say they are waiting for an update instead of showing a renewed quota inferred from the clock.
- **Stale Claude limits keep their reset time.** The panel and widget mark an old percentage as approximate while retaining the last known reset time.
- **Ultra no longer shows a 5-hour limit** when Claude's last known list confirms that the plan has no session window, even if the quota figures are stale.
- **A silent `/usage` refresh is reported as a failure** when Claude Code exits successfully without updating its quota data.

## 0.10.0 {#v0-10-0}

Released on 2026-11-04.

- **Accounts**: a work account and a personal one, each with its own card. An account is a folder Claude Code or the Codex CLI
  reads, named by a `home` in its entry of `providers.json`; the status line is set up and `/usage` asked in each account's own
  folder, the problems name the account, and a folder nobody named is found at the top of the home and offered in the panel with
  **Add it** ([Accounts](./accounts.md)).
- **Settings has an Accounts tab** in place of Providers: add, rename or remove an account, each through a sheet, with the email
  the folder is signed in with under its name ([Settings](./settings.md)).
- **The order and the visibility of the cards moved to the panel**, behind a lock: open it and the cards get arrows, an eye each
  and one on each window, and drag onto one another; a hidden card stays in sight, dimmed, until the lock closes.
- **The welcome has eight pages**: the seventh says what an account is ([The welcome](./welcome.md)).

## 0.9.2 {#v0-9-2}

Released on 2026-11-03.

- **The line of a notification follows Show on the bars.** On Used it says `91% used · resets in 2d 6h`. What makes a notice due is the same in both readings, under 10% and under 30% left ([Notifications](./notifications.md)).
- **The mark on the bar is explained in the reading you chose.** On Used the bar fills the other way and the mark with it, so the rule turns around: a bar longer than the mark is the one that goes too fast. The `i`, the welcome and the docs say so ([Reading the Bars](./bars.md#left-or-used)).

## 0.9.1 {#v0-9-1}

Released on 2026-11-03.

- **The stats follow Show on the bars.** On Used, the row of a window that ended says `35% used` with its bar filled to it, and the verdict says "went up to 62% used or more" and "never went above 38% used" in place of the sentences about what is left. The colour of a row still follows what is left ([Reading the Bars](./bars.md#left-or-used), [Stats](./stats.md)).

## 0.9.0 {#v0-9-0}

Released on 2026-11-03.

- **The bars can read how much is used.** In Settings, General, **Show on the bars** switches between **Left** (`25% left`, as before and still the default) and **Used** (`75% used`). It changes the figure, how far the bar is filled and the pace mark, on the panel and the widget alike; the colour of a bar, the notices and the stats keep following what is left, so a bar at `75% used` is orange. A window with nothing used is an empty bar ([Reading the Bars](./bars.md#left-or-used)).
- **The welcome says so**: its page on the bars says the figure is what is left and where to change it, with the control beside the panel, and its page on Settings names the choice ([The welcome](./welcome.md)).

## 0.8.0 {#v0-8-0}

Released on 2026-11-03.

- **The welcome**: the first time the app opens a version that has it, on a fresh install and on the first update alike, a small window of seven pages says where the app lives, how to read the bars, the tick, the buttons, the stats and the suggestion, and where Settings is. It can be seen again with **Show the welcome again** in Settings, General ([The welcome](./welcome.md)).
- **The pace mark is there from the first minute of a window.** It used to wait until a tenth of the window had passed, so a weekly bar had none for its first 17 hours. Until that tenth the mark says where the window stands and that the quota lasts; the "runs out before the reset" judgment still waits ([Reading the Bars](./bars.md)).
- **The stats list no window shorter than a day, for now.** Several 5-hour windows end in one day and a row has only a date, so they read as duplicates. The verdict is drawn from the weekly windows; how to show the short ones is still to be designed ([Stats](./stats.md)).
- **The panel tells the failures of the app**: a broken `providers.json`, a snapshot the app could not write and a `/usage` that stays silent are problems the panel lists, and the main actor no longer does disk work ([Troubleshooting](./troubleshooting.md)).
- **The skins read better**: nine quota colours reach 3:1 against the bar they are drawn on, the secondary text of five palettes reaches 4.5:1, and the stats, the plan chip and the captions follow the skin. One Dark gets the icon, and the warning figure and the "runs out" phrase take the skin's middle colour.
- **Fixes**: the widget draws each entry of its timeline for that entry's own date; a Codex log line without totals no longer resets what the next one is measured against; the numbers of a log line are clamped and a reset in milliseconds is read as such; the weeks of the easter eggs follow the Gregorian calendar whatever the Mac shows; the usage history is set aside only when its file is damaged; a file that needs two migrations keeps the original as its backup.
- **The download is a clean zip**: it no longer carries AppleDouble entries, so any unarchiver keeps the signature intact.

## 0.7.0 {#v0-7-0}

Released on 2026-11-02.

- **Settings in tabs**: the window shows one section at a time, chosen from a row of tabs (General, Providers, Skin, Notifications,
  Updates), and no longer one long column ([Settings](./settings.md)).
- **The skins are a grid of tiles** in the Skin tab, each with its preview and its name.

## 0.6.0 {#v0-6-0}

Released on 2026-11-02.

- **Skins**: five looks for the panel, the widget and the stats, chosen in Settings: System, Dracula, One Dark, Catppuccin and
  Nord. Each has its own colours, its own bars and its own typeface, in the dark and in the light appearance
  ([Skins](./skins.md)).
- The **licences** of the themes whose colours the skins use are on the [Licences](./licenses.md) page.

## 0.5.1 {#v0-5-1}

Released on 2026-11-02.

- **The pace tick is easier to read**: the tick that says a quota will last is now solid white in the dark appearance and black in the light one. In the dark appearance it was drawn dark grey over the bright green bar.
- **The icons of the easter eggs are bigger and clearer** on the bars and on the cards, and sharp on a Retina display. The cobweb on the bars is now a wrapped candy.
- A bar of an estimated figure fades, and its icon does not.

## 0.5.0 {#v0-5-0}

Released on 2026-11-02.

- **Seasonal easter eggs**: in the week of Halloween, Christmas and Easter, a small icon on the bars and a corner piece on
  the cards, picked at random each time you open the panel ([Seasonal easter eggs](./seasonal-easter-eggs.md)).
- **A bar with a pace tick is as thick as one without**: the Weekly bar was 40% thicker than the 5-hour bar when it had a tick.
- A page of **[Licences](./licenses.md)**.

## 0.4.0 {#v0-4-0}

Released on 2026-11-02.

- **Notifications**, off until you turn them on: _almost out_ (under 10% left), _running low_ (under 30%) and _will run out before
  the reset_, each told once for a window and its reset ([Notifications](./notifications.md)).

## 0.3.0 {#v0-3-0}

Released on 2026-11-02. It is the first version that updates itself, so it is installed by hand over v0.2.0 or v0.1.0.

- **The app updates itself.** It looks once a day, tells you, and installs when you agree; there is a switch and a **Check now** in
  Settings ([Updates](./updates.md)).
- **The menu bar is the icon**, as other apps have it. The percentage and the "▲ N" are gone; a **dot** on the icon says that the
  panel lists a problem, or that an update waits.
- **A launch reads only what changed.** The app remembers when it last read each provider and does not read every log again at
  each start, so an update or a restart no longer repeats the first minute or two of the stats.

## 0.2.0 {#v0-2-0}

- **Stats**: a second view of the panel, behind the chart icon, that says how each window ended, whether you hit the ceiling and
  which models used the tokens ([Reading the Stats](./stats.md)).
- The app asks Claude Code to run `/usage` every 15 minutes, so Claude's quota is the account's.
- Signed with a Developer ID certificate and notarized.

## 0.1.0 {#v0-1-0}

- The first release: the menu-bar panel, the widget and the Settings, for Claude and ChatGPT.
