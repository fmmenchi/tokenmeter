# ADR 0021 — How the facts get in: one interface for every way of filling

Status: proposed (2026-12-09), revision 4

## Context

The facts of an entry (its tokens, its quota, its plan) reach the snapshot by three roads today, and each is built its own
way:

1. **The scan of the logs and of the quota's files.** `ConfiguredSource`, a `ProviderSource`
   ([ADR 0003](./0003-providers-in-one-config-file.md)): `read(since:)` returns a `ProviderReading`, every 60 seconds and at
   every open of the panel. It cannot say that it could not read: a folder that is not there is an empty reading, and
   `UsageIngestor` then marks the provider as read up to now.
2. **Claude Code asked to refresh its own figures.** `ClaudeUsageRefresh` runs `claude -p /usage`, which makes Claude Code
   rewrite the model limits in `.claude.json`; road 1 reads them at the next pass
   ([ADR 0015](./0015-claude-model-usage-refresh.md), amended 2026-11-10). `Meter` schedules it by itself, by name: every 15
   minutes, at a refresh by the person, never twice in a minute, only while the Claude quota switch is on, for each Claude
   account one after the other, and for the default folder when no entry is Claude's. Its outcomes (`refreshed`,
   `unchanged`, `notFound`, `timedOut`, `failed`) go to the log and nowhere else.
3. **A screen of the tool opened for the person.** `MenuContent` writes a `.command` file and opens Terminal on
   `claude /usage`, for a Claude card, by name.

A fourth is designed and not built: a read of the quota from the Codex CLI's documented App Server, on request (the ADR on
provider capabilities, on the branch `docs/provider-capabilities-adr`, not on `main`). Two more were asked about on 2026-12-09:
the same files read through folders the person granted, for a sandboxed build, and a provider's documented API.

Each new road would be another special case in `Meter` or in the panel. And under all of them, where a file is gets found by
the code that opens it:

- **Fifteen files name the home themselves**: ten of `TokenMeterCore`, four of the app and the command-line tool, with
  `FileManager.default.homeDirectoryForCurrentUser`, most as the default of a parameter (`SnapshotStore.commandStore` among
  them, called without it by `Meter` and by the command-line tool), `ProviderConfigFile.defaultURL` with no parameter at all.
  The store's folder is found twice: by `Meter` from Application Support, by the command-line tool from the home.
- **A forgotten parameter compiles and uses the real home.** `Meter` passes a home once, the real one it found itself.
  `Providers.standard(config:home:)` has two defaults that do not depend on each other. `FixRunnerTests` and
  `ProblemDetectorTests` build a `ProblemContext()` on the real home.

The setup of Claude's status line is not one of the roads: it is what makes Claude Code write the file road 1 reads, and it
stays the integration's work ([ADR 0004](./0004-the-claude-status-line.md), [ADR 0005](./0005-problems.md)).

What the app writes outside its bundle, and who writes it:

| Where                                      | What                                                                                                                                                                                  | Written by                     |
| :----------------------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | :----------------------------- |
| `~/.tokenmeter`                            | the script, `providers.json` and its `.bak`, `<id>/statusline-wrapper.sh`, `<id>/original-statusline.json`, `<id>/open-usage.command`, the working folder `<id>/` of a background run | the app                        |
| `~/.tokenmeter`                            | `<id>-statusline.json`, `<id>-statusline.sessions/`                                                                                                                                   | the script, run by Claude Code |
| an account's folder                        | the `statusLine` key of `settings.json`, `settings.json.tokenmeter.bak`                                                                                                               | the app                        |
| the home of an account                     | `.claude.json`, when the app runs `claude -p /usage`                                                                                                                                  | Claude Code, run by the app    |
| `~/Library/Application Support/TokenMeter` | `usage.sqlite` with its `-wal` and `-shm`, a store set aside as damaged, `snapshot.json` for the command-line tool                                                                    | the app                        |
| the app's preferences                      | the switches, the skin, the order of the cards, the dismissals, the notices already sent; read by the command-line tool too                                                           | the app                        |
| the App Group's container                  | `snapshot.json` for the widget                                                                                                                                                        | the app                        |

What it runs: `claude -p /usage` from `ClaudeUsageRefresh`, and `claude /usage` in Terminal through the `.command` file.

## Decision

### A fill

**A `Fill` is one way the facts of an entry get in. Every road the app runs by itself is a `Fill`, and the common code knows
only that.**

```swift
public protocol Fill: Sendable {
    var schedule: FillSchedule { get }
    func fill(_ request: FillRequest) async -> FillResult
}

public enum FillSchedule: Sendable {
    /// It reads files on this Mac and nothing else: it runs at every pass.
    case everyPass
    /// It makes a tool of the provider act. `background`: seconds between two runs nobody asked for, nil when it runs only
    /// when the person asks. `atMostEvery`: seconds that must pass between two runs, also when asked.
    case provider(background: TimeInterval?, atMostEvery: TimeInterval)
}

public struct FillRequest: Sendable {
    public let since: Date
    public let now: Date
    /// True when the person asked, false at a pass or in the background.
    public let asked: Bool
}

public struct FillResult: Sendable {
    public let outcome: FillOutcome
    /// What it read, whatever the outcome: a fill of files hands back its reading at every run.
    public let reading: ProviderReading?
    /// The parts it was to read and could not: "logs", "quota", "plan".
    public let unread: [String]
}

public enum FillOutcome: Sendable {
    /// Something it observed is newer than at its last run: an event, or the time a quota was seen.
    case updated
    /// It ran, and nothing it observed is newer.
    case unchanged
    /// This way is not there: nothing it names exists on this Mac, or the command is not installed.
    case unavailable(String)
    /// It was there and went wrong.
    case failed(String)
}
```

- **The entry is the identity, and a resolver gives it its fills.** The entry of `providers.json` stays the one identity (id,
  title, windows, `home`, `integration`). The resolver in the core returns, for an entry, its `ProviderInfo` and its fills:
  always the one that reads the entry's files, and those its integration registers while it is enabled. It is given the
  `Places` and the app's `Integrations`, so the Claude quota switch, which already turns `ClaudeIntegration` off, turns its
  fills off with it. `providers.json` names files, never a command or a credential.
- **`ProviderSource` is replaced by `Fill`.** `ConfiguredSource` becomes the fill that reads files: its `fill` wraps the
  synchronous `read(since:)` it has, unchanged. A fill keeps its own state (the offsets of the files), so each consumer has
  fills of its own, as each has sources of its own now ([ADR 0010](./0010-the-usage-store.md)): the resolver is called once for
  the collector, once for the ingestor, and again when `providers.json` is read again. `Collector.snapshot` and
  `UsageIngestor.ingest` become `async`; the ingestor still runs one pass at a time, and how (an actor, a queue) is the plan's.
- **What the fill of the files answers.** Its reading always, as today. `unavailable` only when nothing the entry names
  exists: the card is then drawn from the empty reading as it is now, with its hint. `unread` names a part that was there and
  could not be read. The ingestor marks an entry as read when its logs were read, whatever the quota's file did; it does not
  when "logs" is unread or the fill failed. That is the one change of behaviour of this fill, and it is not seen.
- **Fills that reach a provider are run by one rule in the core, not by a method of `Meter`.** The rule is given the fills,
  the time and whether the person asked (the panel's Refresh), and says which run. It keeps, in memory, when each fill last
  started and whether it is running: a relaunch runs them at once, as today. The fills of one integration run one after the
  other. The rule, not the fill, ends a run that lasts too long. A fill with no `background` interval runs only when asked.
- **A `provider` fill whose result has `updated` and no reading has made a tool rewrite its files**: one ordinary pass is asked
  for, not as a request of the person, together with any other asked for meanwhile, after the pass in progress if there is
  one.
- **A reading that is not from a file** is held in memory, for each entry and fill, by the object that builds the snapshot,
  and put together there with the files' reading: for a quota of the same window and scope the latest observation wins, and
  at the same time the higher figure. It is lost at a relaunch. The store receives it as history and is never read to build a
  card ([ADR 0010](./0010-the-usage-store.md), [ADR 0019](./0019-a-window-can-reset-early.md)). No fill built by this ADR
  returns one: the rule is fixed here and built with the first fill that does.
- **Outcomes are kept in memory, for each entry and each fill of the collector's, and go to the log.** They are not in the snapshot and the panel says
  nothing of them: ADR 0015 decided that the `/usage` run says nothing to the person, and that holds. Saying them is a change
  of the panel, with its proposal first.

**The rule on reaching a provider.** This revises [ADR 0001](./0001-app-architecture.md), which excludes polling a provider
and names `claude -p` on a timer; ADR 0015's amendment brought that run back without saying so there. As it now is:

- in the background, a provider is reached only by a fill that an ADR names, with the interval that ADR gives: today the
  `/usage` run of ADR 0015, every 15 minutes;
- when the person asks, only through the tool's own documented interface, run as the tool: tokenmeter reads no credential,
  calls no internal endpoint, and never puts what it gets in place of the local history;
- a stale figure is still labelled, and a run that ends does not make it fresh.

Which schedule a fill declares is what its author wrote: the rule reads it and cannot check it. A fill that says `everyPass`
and reaches a provider is a defect that only review finds.

What this makes of the roads:

| Road                          | As a fill                                                                                                                       | Built by this ADR     |
| :---------------------------- | :------------------------------------------------------------------------------------------------------------------------------ | :-------------------- |
| Logs and quota files          | `everyPass`; its reading at every run                                                                                           | yes                   |
| `claude -p /usage`            | `provider(background: 900, atMostEvery: 60)`, one for each Claude entry; `updated` with no reading when the copy changed        | yes                   |
| Codex App Server              | `provider(background: nil, …)`; `updated` with a reading                                                                        | no: a plan of its own |
| Files through granted folders | `everyPass`; `unavailable` or `unread` when a grant is missing. Where grants live is not decided: not in `Places` as built here | no: not decided       |
| A provider's hosted API       | a `provider` fill, and an ADR for its credential                                                                                | no: not decided       |

Two things change for a person with an unusual file, and are chosen: with no Claude entry in `providers.json` there is no
`/usage` run (today the default folder gets one); and each Claude entry has its own clock where today there is one for all.

Opening a tool's own screen (road 3) is not run by the app and is not a fill. It stays where it is, in `MenuContent`, until an
action of an integration is decided: `ProviderIntegration` has problems and fixes and nothing that carries it
([ADR 0005](./0005-problems.md)).

The code that starts a process stays in the core, where its ten tests are (`ClaudeUsageRefreshTests`); `Meter` owns the
timer and the tasks.

### Places

**A place is given to the code that needs it, and no code finds one by itself.**

- **`Places` names the locations the app knows by itself**: the person's home, tokenmeter's own folder (`~/.tokenmeter`), the
  configuration file, and the folder of the store and of the command-line tool's snapshot. It is a value with those URLs,
  made at the start and passed down; a fill that reads files receives it.
- **No function of `TokenMeterCore` has a default for the home or for a file under it, and none calls
  `homeDirectoryForCurrentUser`.**
- **`DirectPlaces(home:)` puts every place under the home it is given**: the app gives the real home, a test a temporary
  folder. The configuration file and the store's folder can be given apart, as the tests give them today. It is the only
  implementation.
- **The `~` of `providers.json` keeps its meaning**: the person's home, as `Places` gives it. An entry's `home` is resolved
  against it and serves the integration, not the readers ([ADR 0014](./0014-accounts-and-the-home-of-a-provider.md)).
- **The roots that make a `Places` are three**: `Meter`, which hands it to its views and to its detached work; the
  command-line tool's `main.swift`; the probe's `main.swift`. The widget makes none: it reads the App Group through
  `SnapshotStore.appGroupStore()`, which stays a static outside `Places`.

### In what order

Three steps, each one a plan of its own with its tests. Accepting this ADR accepts the three; each plan is approved apart.

1. `Places`. Nothing a person sees changes. One thing changes underneath: the store's folder, found twice today, is given
   once; the app gives it apart, from Application Support, as it finds it now.
2. `Fill` with the fill of the files alone: `ProviderSource` goes, the collector and the ingestor become `async`. Nothing a
   person sees changes; the ingestor stops marking as read an entry whose logs it could not read.
3. The `/usage` run as a fill and the rule out of `Meter`. Nothing a person sees changes, apart from the two cases chosen
   above.

### The ADR on provider capabilities

This ADR replaces it. That text is on the branch `docs/provider-capabilities-adr`, not on `main`; its file says "accepted
(2026-11-22)" and carries the number 0018, which `main` has used since for the widget.

- **Kept**: the entry as the identity; what a provider can do, composed and optional; the four outcomes; each implementation
  owning how it obtains its facts; the background apart from a request; its limits on reaching a provider, now in the rule
  above; "a completed request is not `updated` unless its observation time advances".
- **Changed**: the action is a `Fill` with a schedule, not a capability beside `ProviderSource`; the code that starts a
  process is in the core with its tests, not in the app with a new test target; a live reading is held in memory beside the
  snapshot, not persisted to be read back.
- **Not carried over**: the panel's shared Refresh with its four states, which waits for its proposal; the action that opens
  a tool's screen.
- **Its plan is withdrawn.** The plan of the Codex fill is written anew from this ADR, and what that ADR asked to test before
  a plan stands as its precondition: routing by account home, a process that fails or hangs, and precedence between a live
  answer and a newer log line.

[ADR 0019](./0019-a-window-can-reset-early.md) says of that ADR that whichever is merged second takes the next free number:
that sentence is amended with this one. The branch and its file are left as they are until Fabio says what to do with them.

## What `Places` does not govern

These still reach outside the app after this ADR, and are listed so that the next decision starts from them:

- a folder named by an absolute path found in a file: a project's `.claude/settings.json` under the `cwd` of a transcript
  (`ProjectStatusLines`), an entry written by hand with a path outside the home;
- where a tool's executable is looked for: `/opt/homebrew/bin`, `/usr/local/bin` and the `PATH` (`ClaudeUsageCommand.locate`);
- the listing of the top of the home, and the read of Claude Code's `.claude.json` and of Codex's `auth.json` for an account's
  email (`AccountFolders`);
- a path handed to another program: the script's path written into `settings.json`, the folder and the variable given to
  `claude`, the `.command` file given to Terminal;
- the bundle (the script, the embedded command-line tool), the App Group, the app's preferences, `TOKENMETER_SNAPSHOT`;
- the script itself, which names `$HOME/.tokenmeter` in shell and is run by Claude Code.

## What is not decided here

- **A build for the Mac App Store.** Nothing here makes one possible. Read on 2026-12-09, not exhaustively: guidelines
  2.4.5(i) sandbox, (ii) no code installed in shared locations, (iii) no launch at login without consent (the app registers its
  login item on first run without asking), (vii) updates only by the store; 2.5.2 nothing read or written outside the
  container; 5.1 on reading another tool's credentials file; 5.2.2 permission under the providers' terms to show their figures.
  What a build links and is entitled to (Sparkle, the entitlements, the keys of `Info.plist`) is a difference between targets.
- **Access to granted folders.** `unavailable` and `unread` give a fill a way to say that a grant is missing. Nothing else is
  known or claimed: `Places` as built here is a value of a few URLs made at the start, and holds no grant. A probe in a
  sandboxed debug build comes before any design.
- **A provider's hosted API.** On 2026-12-09 the consumer terms and the documentation pages read for Anthropic and OpenAI
  showed none that gives the quota of a plan; Anthropic's usage and cost API needs an organization's Admin key and reports the
  organization's API usage, not a plan's quota. The Codex App Server is a documented interface of an installed tool, not a
  hosted API, and is the third row of the table.
- **An action of an integration** that opens a tool's own screen.
- **The panel's words for the four outcomes**, and whether the widget and the command-line tool show them.
- **Two builds side by side**: the bundle identifier, the App Group, where the command-line tool finds the store.

## Consequences

- A new way of filling is a type that conforms to `Fill` and a line where its integration registers it. `Meter`, the
  collector and the panel do not change for it.
- An entry whose logs could not be read is no longer marked as read.
- This is not a refactoring. Step 1 is. Steps 2 and 3 change the collector and the ingestor (now `async`), the tests that
  call `read(since:)` and `ingest` (about fifty calls), the probe, and how `Meter` schedules; each can break the 60-second
  pass.
- Revised: ADR 0001 (reaching a provider), ADR 0003 (the protocol), ADR 0010 where it names the sources, and
  `.agents/doc/architecture.md` ("every provider is a `ProviderSource`"). Kept: ADR 0015, whose cadence becomes the schedule
  of one fill, and ADR 0005. Replaced: the unmerged capabilities ADR.
- The interface is fixed with two fills built and three imagined. The rule for a reading that is not from a file is written
  before the first fill that returns one.
- A wrong home can no longer happen by forgetting a parameter in the core. It can still happen through what `Places` does not
  govern.

## Alternatives

- **Keep `ProviderSource` and add capabilities beside it** (the unmerged ADR). Two contracts for one question, and the scan
  still cannot say that it failed.
- **Make every road a `ProviderSource`.** The first revision said so in a sentence. Sources are read every 60 seconds, so a
  road that reaches a provider would be polled, and `read(since:)` has no outcome.
- **Only `Places`** (revision 2). It removes the found home and leaves the three roads as they are, which is not what was
  asked.
- **A compile-time switch** (`#if SANDBOX` around each path). It puts the knowledge of where things are in every file that
  opens one. A difference between targets will exist anyway for what is linked and entitled.

## Reviews

Revision 1 was read on 2026-12-09 by two readers that had not seen the reasoning (`.agents/reviews/`). Their findings took out
`Abilities`, the move of the process out of the core, the claim that `Places` was shaped for granted folders and an API
reading as a `ProviderSource`, and left revision 2 with `Places` alone. Fabio read revision 2 and found the interface that
unifies the roads missing: revision 3 put it back as `Fill`. Two new readers read revision 3. Their findings gave revision 4
the request and the result as types, the reading apart from the outcome, fills of its own for each consumer, the live reading
held in memory and not in the store, the Claude switch through the integration, the outcomes kept out of the panel, ADR 0001
named as revised, the capabilities ADR's plan withdrawn, and road 3 and the granted folders taken back out of what is decided.
