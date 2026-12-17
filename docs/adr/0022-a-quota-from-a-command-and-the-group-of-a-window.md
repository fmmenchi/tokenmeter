# ADR 0022 — A quota read from a command, and the group a window belongs to

Status: accepted (2026-12-17, with the plan of the [Antigravity](../features/2026-12-16-antigravity/index.md) feature; Fabio
chose the variant and said "arriva in fondo": written and accepted in one step, on that word)

## Context

Google Antigravity sells a plan whose limits are the ones the app draws, a five-hour window and a weekly one, and its command
line, `agy`, prints them: `agy usage --json`. Read on 2026-12-17 with version 1.5.32, on an account with one group, and in
Google's pages:

- The answer is `command.data.groups[]`, each group with a `name` ("Gemini Models"), a `description` and its `buckets[]`; a
  bucket has an `id` (`gemini-weekly`), a `name`, a `description`, a `window` (`weekly`), a `remaining_fraction` from 0 to 1
  and a `reset_time` in ISO 8601, UTC. A group has no id: its name is what names it. The pages say a bucket may be "a
  percentage or a count", that Free and AI Plus have the weekly alone and Pro and Ultra both windows, and that the command
  is not available to a login with a Gemini API key. The five-hour bucket's spelling was not seen.
- The command asks Google's backend as the signed-in account and prints nothing when it cannot: with no network it exits 1
  with no output. There is no file to read between two runs. It reports no plan and counts no tokens; the CLI keeps its
  conversations in `~/.gemini/antigravity-cli/`, but no readable log of tokens.
- `agy login --status` prints `Signed in as <email> (Google OAuth).`; the login is one per Mac, and changing it is `agy logout`
  and `agy login`. The file `~/.gemini/google_accounts.json` is the Gemini CLI's, another tool with another login, and is not
  read.

The app draws one bar for each window of an entry, and names a window by its length ([ADR 0002](./0002-quota-model-and-data-sources.md)):
here an entry has two windows of the same length, one for each group. Every entry reads files, synchronously, as a
`ProviderSource` ([ADR 0003](./0003-providers-in-one-config-file.md)); the one road that runs a tool, `claude -p /usage`, is a
method of `Meter` ([ADR 0015](./0015-claude-model-usage-refresh.md)). [ADR 0021](./0021-how-the-facts-get-in.md), proposed,
makes every road a `Fill`, holds a reading that is not from a file in memory beside the snapshot, and says: "No fill built by
this ADR returns one: the rule is fixed here and built with the first fill that does." An account is an entry with a `home`,
the folder a tool reads ([ADR 0014](./0014-accounts-and-the-home-of-a-provider.md)); this login has no folder of its own to
name. The store keys a reading by provider, length, scope and reset time ([ADR 0010](./0010-the-usage-store.md),
[ADR 0019](./0019-a-window-can-reset-early.md)): two groups' weekly windows that reset at the same minute would be one row.
The widget shows one card, with at most two gauges ([ADR 0018](./0018-a-widget-per-account.md)).

The [proposal](../features/2026-12-16-antigravity/proposal.md) chose one card for the login, with a section for each group.
Five things are structural: that a window belongs to a group; that the facts come from a command and where its reading lives;
that an entry without a folder is an account; that the store keeps the group; and that the widget chooses a group.

## Decision

- **A window can belong to a group.** `WindowSpec` gains `group: String?`, the group's name as the command gives it, not
  translated and not shortened. A grouped window is a window of the entry like any other: it has a bar, a pace mark, a
  notice, a figure in the menu bar and a strip in the stats; a model's limit can be part of it (`scope`), as today. The id of
  a window becomes `group/name`, with `:scope` after it, and stays `name` and `name:scope` where there is no group, so
  every id the preferences hold keeps its meaning. A reported quota carries the group too (`ReportedQuota.group`). The
  snapshot builder draws, for a grouped quota, the entry's window of that length with the group, in the order the quotas
  come; a reading with grouped quotas replaces the entry's ungrouped windows, which are drawn only while no group was read
  (the states "not installed" and "signed out", with the entry's hint). A bucket whose `window` the app does not know
  becomes a window named by the bucket's own name, with no length and so no pace mark. A group's name is its key: a group
  the provider renames is a new group in the preferences and in the store.
- **The command is a fill, as ADR 0021 writes it, and the first that returns a reading.** The types of ADR 0021 are built as
  written there: `Fill`, `FillSchedule`, `FillRequest`, `FillResult`, `FillOutcome`. The Antigravity fill declares
  `provider(background: 600, atMostEvery: 60)`: every ten minutes in the background, because a reading is old after ten
  (ADR 0002) and at fifteen the figure would read "~" a third of the time; when the person refreshes, never twice in a
  minute. It runs `agy usage --json`, the executable found where `claude` is looked for (ADR 0015) and on `PATH`, with the
  app's own timeout; it hands back `updated` with a reading whose quotas carry the group, their time of observation and the
  reading's `quotaUpdatedAt` set to the run's time; `unavailable` when `agy` is not there, or when the command says the login
  is an API key; `failed` with the first line of what the command said otherwise. Nothing of the command's output is kept but
  the quotas.
  - **The reading lives beside the collector, in memory**, as ADR 0021 says: `Meter` keeps the latest result of each fill for
    each entry and hands it to `Collector.snapshot(live:now:)`, which puts it together with the files' reading by the rule
    of ADR 0021, for a quota of the same window, group and scope the latest observation wins and at the same time the
    higher figure. It is lost at a relaunch, and read again within the first minute. The store receives it as history,
    source `live`, and is never read to build a card.
  - **An `unavailable` reason is the card's hint.** ADR 0021 keeps the outcomes of a fill out of the snapshot and leaves
    saying them to a proposal of the panel. The proposal of this feature is that proposal, for this one case: for an entry
    whose quota has no file to fall back on, the reason of `unavailable` takes the place of the entry's `setupHint` on the
    card ("not available with a Gemini API key login"). A `failed` run says nothing, as ADR 0015 decided for `/usage`: the
    last reading stays, old, with its age.
  - **`Meter` schedules it** beside the `/usage` run of ADR 0015, with the same clock shape, until the rule of ADR 0021's
    step 3 is built in the core and takes both. The resolver of ADR 0021 is not built here either: `Meter` finds the entries
    of the fill by their integration, as it finds Claude's. Both are named so that ADR 0021's plan removes them.
- **An entry without a folder is an account.** `AccountTool` gains `antigravityCLI`: its seed entry is `antigravity`, its
  name "Antigravity CLI", and it has no folder (`hasFolder` is false): `home` is never written for it, the sheet shows a
  Login line in place of the folder, the row of Accounts shows who is signed in and, on hover, where `agy` is. The login's
  email comes from `agy login --status`, run only when Accounts or the sheet shows it, never at a reading and never written.
  The tool's default folder is the CLI's own, `~/.gemini/antigravity-cli/`, used for one thing: the detection of ADR 0014.
  A folder that holds the CLI's `cli.log` is the sign that the CLI was used on this Mac; when no entry has the tool's
  integration, the banner of a folder nobody named says "The Antigravity CLI is not in providers.json", and Add it writes
  the entry. The seed gains the entry for a new install, with `integration: "antigravity-cli"`, `windows: [300, 10080]`, a
  hint and no `log`, `quota` or `plan`; an existing file is not migrated, it gets the banner. `AntigravityIntegration` has
  the tool and no problem and no fix of its own. Since the login is one per Mac, a second entry of the tool shows the same
  login; nothing forbids it, and the detector counts the tool as named when any entry has it.
- **An entry says whether it counts tokens.** `ProviderInfo.countsTokens` is true when the entry has a `log`, and the
  snapshot carries it (`ProviderSnapshot.countsTokens`, true when absent, so a snapshot of before reads as before). The
  detail line of a window and the stats of an entry that counts none say the quota alone, and the card of all providers
  leaves it out, as it leaves out every entry with no tokens.
- **The store keeps the group: schema 6.** The `readings` table gains `grp TEXT NOT NULL DEFAULT ''` in its primary key, and a
  file of version 5 is rebuilt once with `''` for every row, as version 4 was for the parts. `Reading.group` follows
  `scope`'s shape: nil in Swift, `''` in SQLite. The stats of an entry are computed for each group the readings hold, the
  ungrouped first as today, each with the entry's lengths: the verdict counts every window of the card, whatever its
  group. The command-line tool opens the store read-only at version 6 and no other: as at every schema change, it needs the
  app to have run once after the update.
- **The widget chooses the account, then the group.** The intent gains a second parameter, the group, whose choices depend
  on the account chosen (`IntentParameterDependency`); `WidgetGauges.gauges(of:group:at:)` draws the first two windows of
  that group, or of the card's first group when none was chosen, or the card's ungrouped windows when it has no group. The
  snapshot does not change for it: the groups are in the windows.
- **Where a window is named, the group comes first.** A notice is titled "Antigravity · Gemini Models · Weekly"; the
  command-line tool writes "Gemini Models · Weekly" and adds `group` to each window of its JSON, within version 1 (ADR 0017);
  the menu bar's figure of a card is the lowest window of any group, which is what the rule already says.

The rule of ADR 0021 on reaching a provider in the background holds: a provider is reached only by a fill an ADR names with
its interval. This ADR names one, `agy usage --json`, every 600 seconds, and `agy login --status` only when the person opens
Accounts or the sheet. tokenmeter reads no credential and calls no endpoint: `agy` does, as the person's own login.

## Consequences

- A relaunch shows the Antigravity card with its windows unknown for up to a minute, until the first run; the age line then
  says when the command ran.
- The Antigravity CLI is asked every ten minutes while the app runs, a request to Google's backend made by the CLI with its
  own login. A Mac without `agy` runs nothing: the fill says `unavailable` without a process.
- A new install gets a third card, for a tool it may not have, with the hint to install and sign in: as Claude's and ChatGPT's
  cards wait for their files today (ADR 0003). An existing install sees a banner only when the CLI was used on this Mac.
- The schema change is the fifth; an older app refuses a store of version 6, as always.
- A bucket that is a count, documented and never seen, is not built: its key in the JSON is not known, and a name invented
  for it would never match. It is drawn in the proposal's states, and comes with the first one seen. Until then such a bucket
  is a window with no figure.
- The word for the five-hour bucket is not known: a window the parser does not know is drawn by the bucket's own name with no
  pace mark, so it is seen and not lost, and the parser learns the word when a plan with two windows is read.
- ADR 0021 is helped, not pre-empted: its types are built as it wrote them, with one fill behind them; its step that
  replaces `ProviderSource`, its resolver and its rule in the core will remove `Meter`'s two clocks and the two finders of
  entries. The rule of a reading held in memory is now fixed, here, as ADR 0021 said it would be.
- A group's name as the key means that the preferences and the history of a group the provider renames start again under the
  new name; the old rows stay in the store under the old one.
- Not verified until a plan with two groups and two windows is read: the five-hour bucket's `window`, two groups in one
  answer, the `unavailable` text of an API-key login, and the widget's dependent parameter on a real desktop.

## Alternatives

- **A card for each group** (variant B of the proposal). The store, the stats, the widget and the menu bar stay as they are;
  the entry becomes several cards, with a placeholder before the first reading and a map from entry to cards in the collector
  and the detector. Drawn and not chosen: an account is one card, as for every other provider.
- **One bar for the account with the groups as model lines** (variant C). The bar would be the minimum of the groups, a figure
  derived by the app, which ADR 0002 forbids.
- **The group in `scope`.** A scoped window is a model's limit, part of the window of the same length; the stats skip it and
  the widget draws it as an inner ring. A group is a window in its own right.
- **The group in the provider id** (`antigravity#gemini`). The entry would no longer be the identity (ADR 0014, ADR 0021).
- **Wait for ADR 0021 to be built.** It is proposed and large; this ADR builds its types as written and one fill, which its
  own plan asks to do first, and leaves the rest to it.
