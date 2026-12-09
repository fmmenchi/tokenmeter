# ADR 0021 — How the facts get in: places are given, not found

Status: proposed (2026-12-09), revision 2

## Context

The app reads the files of other tools in the person's home and writes a few of its own. Where those files are is found by the
code that uses them, each time:

- **Fifteen files name the home themselves**: ten of `TokenMeterCore`, four of the app and the command-line tool, with
  `FileManager.default.homeDirectoryForCurrentUser`. Most take it as a parameter with that default
  (`home: URL = FileManager.default.homeDirectoryForCurrentUser`); some have no parameter at all (`ProviderConfigFile.defaultURL`,
  `SnapshotStore.commandStore`, the store's folder in `Meter`). `ConfiguredSource` expands the `~` of `providers.json` against
  the home it is given.
- **A forgotten parameter compiles and uses the real home.** `Meter` passes no home anywhere. `Providers.standard(config:home:)`
  has two defaults that do not depend on each other, so a caller that gives a home and no config file migrates the real
  `providers.json`. `FixRunnerTests` and `ProblemDetectorTests` build a `ProblemContext()` on the real home.

What the app writes outside its bundle, and who writes it:

| Where                                      | What                                                                                                                                                                                  | Written by                     |
| :----------------------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | :----------------------------- |
| `~/.tokenmeter`                            | the script, `providers.json` and its `.bak`, `<id>/statusline-wrapper.sh`, `<id>/original-statusline.json`, `<id>/open-usage.command`, the working folder `<id>/` of a background run | the app                        |
| `~/.tokenmeter`                            | `<id>-statusline.json`, `<id>-statusline.sessions/`                                                                                                                                   | the script, run by Claude Code |
| an account's folder                        | the `statusLine` key of `settings.json`, `settings.json.tokenmeter.bak`                                                                                                               | the app                        |
| the home of an account                     | `.claude.json`, when the app runs `claude -p /usage`                                                                                                                                  | Claude Code, run by the app    |
| `~/Library/Application Support/TokenMeter` | `usage.sqlite` with its `-wal` and `-shm`, a store set aside as damaged, `snapshot.json` for the command-line tool                                                                    | the app                        |
| the App Group's container                  | `snapshot.json` for the widget                                                                                                                                                        | the app                        |

What it runs: `claude -p /usage` from `ClaudeUsageRefresh`, and `claude /usage` in Terminal through the `.command` file.

The question that brought this up is a build for the Mac App Store, which runs in the sandbox. There every one of these
defaults would point into the app's container, where the tools' folders do not exist: the app would write its own
`providers.json` there as on a first run and say of each tool that its folder was not found. That build is not decided
(below); what it showed is that the code cannot say what it reaches.

## Decision

**A place is given to the code that needs it, and no code finds one by itself.**

- **`Places` names the locations the app knows by itself**: the person's home, tokenmeter's own folder (`~/.tokenmeter`), the
  configuration file, and the folder of the store and of the command-line tool's snapshot. It is a value with those URLs,
  made at the start and passed down.
- **No function of `TokenMeterCore` has a default for the home or for a file under it, and none calls
  `homeDirectoryForCurrentUser`.** A function that needs a place does not compile without one.
- **`DirectPlaces(home:)` puts every place under the home it is given**, as the code does now: the app gives the real home, a
  test gives a temporary folder (`.agents/doc/architecture.md`: fixtures never touch real logs). The configuration file and the
  store's folder can be given apart, as the tests give them today. It is the only implementation.
- **The `~` of `providers.json` keeps its meaning**: the person's home, as `Places` gives it. An entry's `home` is resolved
  against it and serves the integration, not the readers ([ADR 0014](./0014-accounts-and-the-home-of-a-provider.md)); `Places`
  does not hold accounts, which come from a file that is read again at every detection.
- **The roots that make a `Places` are three**: `Meter`, which hands it to its views and to its detached work; the
  command-line tool's `main.swift`; the probe's `main.swift`. The widget makes none: it reads the App Group through
  `SnapshotStore.appGroupStore()`, which stays a static outside `Places`.

How a reading is produced does not change: `ProviderSource` and `ConfiguredSource` ([ADR 0003](./0003-providers-in-one-config-file.md)),
with `Providers.standard` taking the `Places`.

Nothing a person sees changes. It is a refactoring: the same files read and written, the same commands run from the same
code, and the tests as they are apart from giving a `Places` where they gave a home.

## What `Places` does not govern

These still reach outside the app after this ADR, and are listed so that the next decision starts from them:

- a folder named by an absolute path found in a file: a project's `.claude/settings.json` under the `cwd` of a transcript
  (`ProjectStatusLines`), an entry written by hand with a path outside the home;
- where a tool's executable is looked for: `/opt/homebrew/bin`, `/usr/local/bin` and the `PATH` (`ClaudeUsageCommand.locate`);
- the listing of the top of the home and the read of Codex's `auth.json` for an account's email (`AccountFolders`);
- a path handed to another program: the script's path written into `settings.json`, the folder and the variable given to
  `claude`, the `.command` file given to Terminal;
- the bundle (the script, the embedded command-line tool), the App Group, `TOKENMETER_SNAPSHOT`;
- the script itself, which names `$HOME/.tokenmeter` in shell and is run by Claude Code.

## What is not decided here

- **A build for the Mac App Store.** Nothing here makes one possible. Read on 2026-12-09, not exhaustively: guidelines
  2.4.5(i) sandbox, (ii) no code installed in shared locations, (iii) no launch at login without consent (the app registers its
  login item on first run without asking), (vii) updates only by the store; 2.5.2 nothing read or written outside the
  container; 5.1 on reading another tool's credentials file; 5.2.2 permission under the providers' terms to show their figures.
- **Access to granted folders.** Whether `Places` can carry it is not known. A reviewer's reading of the code says it needs at
  least: a place asked for by name that hands back the URL to use, in a form that can wait for a process; a failure for each
  place at each pass; a record of grants beside `providers.json`, keyed by entry; a way for a `ProviderSource` to say that it
  could not read, which `read(since:)` does not have and without which an empty reading is stored as a good one; and the whole
  home, because `~/.claude.json` is a file in it and not in `~/.claude`. None of that is built or claimed. A probe in a
  sandboxed debug build comes before any design.
- **What a build can and cannot do** (set up the status line, run a provider's command, open Terminal, the login item,
  updates). What a build links and is entitled to (Sparkle, the entitlements, the keys of `Info.plist`) is a difference
  between targets, not a value asked at run time; the rest belongs with the provider's optional actions in the ADR on provider
  capabilities.
- **Where a process is started.** `ClaudeUsageRefresh` stays in the core with its ten tests; moving it is the capabilities
  ADR's matter.
- **A reading that is not a file.** It is not a `ProviderSource`: sources are read every 60 seconds, and
  [ADR 0001](./0001-app-architecture.md) excludes polling a provider. It would be a provider's action, on request.
- **Two builds side by side**: whether they would share the bundle identifier and the App Group, and where the command-line
  tool would find the store of a sandboxed app.

The ADR on provider capabilities is on the branch `docs/provider-capabilities-adr`, not on `main`; its file says "accepted
(2026-11-22)" and carries the number 0018, which `main` has used since. It needs its number and its status settled before
either ADR is built on the other. They touch the same code (`Meter`, the `/usage` refresh): the second one built is rebased on
the first.

## Consequences

- A wrong home can no longer happen by forgetting a parameter in the core. It can still happen through what `Places` does not
  govern.
- The change is wide and mechanical: twelve files of `Sources/` and `App/` take a home as a parameter today and change their
  signature, their callers change with them (about twenty-five files in all), and twelve test files follow. No behaviour is
  meant to change, so a difference in a test's result is a mistake in the refactoring.
- `Places` is added before any second implementation exists, and may never have one. It pays for itself by the two defects it
  removes (the independent defaults of `Providers.standard`, the tests on the real home) and by making the list above the
  whole of what is left.

## Alternatives

- **A compile-time switch** (`#if SANDBOX` around each path). It puts the knowledge of where things are in every file that
  opens one, which is the present defect. A difference between targets will exist anyway for what is linked and entitled.
- **One type for everything**: where a file is, how a reading is made and what a build may do. The first revision of this ADR
  proposed three types at once; the reviews showed that the second decided nothing and the third decided a store build that
  is not decided.
- **Wait for the decision on the store.** The refactoring removes two defects that are there today, and the decision is easier
  with the list of what reaches outside the app.

## Reviews

Revision 1 was read on 2026-12-09 by two readers that had not seen the reasoning, one against the code and the other ADRs, one
as an engineer of sandboxed Mac apps (`.agents/reviews/`). Their findings took out of the decision `Abilities`, the move of the
process out of the core, the claim that `Places` was shaped for granted folders, and an API reading as a `ProviderSource`; they
corrected the meaning of `~`, the count of roots, the list of what is written, and what the tests need.
