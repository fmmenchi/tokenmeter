---
title: Install and Run
sidebar_label: Install and Run
sidebar_position: 1
---

# Install and Run

Build the app, give it a signing team and keep it running in the menu bar.

## Intent

Go from a clean checkout to a gauge icon in the menu bar whose panel shows your bars. Turning on
the Claude quota and the desktop widget are the next two guides.

## Prerequisites

- macOS 14 or later, and Xcode with the Swift 6 toolchain.
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`.
- An Apple signing team. The widget reads the snapshot through an App Group, and an App Group
  needs a team ([ADR 0001](../adr/0001-app-architecture.md)). A free Personal Team
  builds and runs, but its provisioning profile lasts seven days: rerun `./scripts/install.sh` to
  renew it. The paid Apple Developer Program gives a profile that lasts a year
  ([ADR 0008](../adr/0008-signing-and-distribution.md)). The bundle identifiers are
  `com.fmmenchi.tokenmeter.app` and `.app.widget`; one that another team already registered cannot
  be registered by yours, so a fork changes them in `project.yml`.
- Claude Code and/or the Codex CLI: both providers are read from what those tools leave on disk.

## Step 1: Set your team

```bash
cp Local.xcconfig.example Local.xcconfig
```

Open `Local.xcconfig` (git-ignored) and replace `XXXXXXXXXX` with your team ID. It is listed under
Xcode, Settings, Accounts, or by `defaults read com.apple.dt.Xcode IDEProvisioningTeamByIdentifier`.

## Step 2: Generate the project and build

```bash
xcodegen generate
xcodebuild -project TokenMeter.xcodeproj -scheme TokenMeter -configuration Debug \
  -derivedDataPath .build/xcode -allowProvisioningUpdates build
```

The `.xcodeproj` is generated from `project.yml` and is not committed. Run `xcodegen generate`
again after adding or removing source files.

## Step 3: Run it

```bash
open .build/xcode/Build/Products/Debug/TokenMeter.app
```

To try the branch you have checked out, without installing it, one command does steps 2 and 3: it builds, quits the
TokenMeter that is running, copies the build to `~/Applications` and opens it from there. The copy in `/Applications` is not
touched. It shows your own data, so this is the way to see a change before it is merged.

```bash
./scripts/preview.sh
```

The widget is covered too: its gallery in Edit Widgets ignores an app inside a hidden folder such as `.build`, and two
registered copies of the same widget hide both, so the script unregisters the build and registers the copy. A widget already
on the desktop may stay grey: remove it and add it again.

To go back, end the preview. Its copy in `~/Applications` is the same widget as the installed one and, while both are
registered, macOS shows neither: the old picture or a grey box stays on the desktop. `--done` quits the preview, deletes and
unregisters its copy, registers `/Applications/TokenMeter.app` again and opens it.

```bash
./scripts/preview.sh --done
```

The app has no Dock icon and no window: look for the gauge icon in the menu bar and click it to
open the panel. Without a team the app still runs, but the panel warns that the widget cannot read
the snapshot.

## Step 4: Install it and let it start at login

One command builds the app, installs it in `/Applications` and sets up the Claude status line
([ADR 0004](../adr/0004-the-claude-status-line.md)):

```bash
./scripts/install.sh
```

It runs [Package and Distribute](./package-and-distribute.md), copies the app, starts it, and runs
`scripts/install-statusline.sh`, which puts `claude-statusline.sh` in `~/.tokenmeter/` and points
`statusLine` in `~/.claude/settings.json` at it. If you already have another status line, it is left
alone and the script says so: see [Enable the Claude Quota](../use/enable-claude-quota.md).

![The Settings window with the Launch at login switch on](../assets/settings.png)

The app **registers itself to start at login the first time it runs**
([ADR 0007](../adr/0007-login-item-plan-name-and-settings.md)). You will see it under System Settings, General, Login
Items. The Settings icon of the panel opens a window with a **Launch at login** switch; if you turn it off the app never
turns it back on. Run the copy in `/Applications`: the registration belongs to the copy that
registered it.

:::info[Verified]
The zip's app, copied to `/Applications`, starts from there with a valid signature and the widget
registered at that path.
:::

## Check from the terminal

```bash
swift run tokenmeter-probe
```

Prints each provider's 5h and 7d window with its tokens and remaining quota. If the probe shows the
numbers you expect and the panel does not, the problem is in the app, not in the data.

## Related

- [Enable the Claude Quota](../use/enable-claude-quota.md)
- [Add the Widget](../use/add-the-widget.md)
- [Troubleshooting](../use/troubleshooting.md)

## The developer menu of a debug build

A debug build, the one `./scripts/preview.sh` makes, has a hammer button in the panel's row of buttons. Its menu forces the event
that the [seasonal easter eggs](../use/seasonal-easter-eggs.md) are drawn for (Halloween, Christmas, Easter, or the real
calendar) and picks the pieces again, so they can be seen outside their week. It is in `App/TokenMeter/EasterEggs/DevMenu.swift`,
wrapped in `#if DEBUG`: a release does not contain it (the symbols are absent from the release binary), and nobody who installs
the app can reach it. It is a deliberate exception to the rule of no mock modes, asked for by the author.
