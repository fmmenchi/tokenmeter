---
title: Data Sources
sidebar_label: Data Sources
sidebar_position: 5
---

# Data sources

tokenmeter reads no data from the network and holds no credentials. Everything comes from files
the CLIs leave on your machine, and from one command the app runs: the Antigravity CLI's, which asks Google's backend as the
account it is signed in with ([ADR 0021](../adr/0021-how-the-facts-get-in.md),
[ADR 0022](../adr/0022-a-quota-from-a-command-and-the-group-of-a-window.md)). The one request the app makes of its own, once a
day, is for the list of versions that says whether an update is out ([ADR 0011](../adr/0011-updates.md)); it carries nothing about
you.

## Source rule

Quota and token readings come only from local files left by Claude Code or the Codex CLI, including the file written by
Claude Code's status line, and from the answer of a provider's own command line tool. tokenmeter does not call any provider's
internal or undocumented usage endpoints, use a CLI credential to request quota, or use browser sessions to fetch it. It can
run Claude Code's `/usage` in the background or open its interactive screen; Claude Code may contact its own server and update
its local usage copy, which tokenmeter then reads ([ADR 0015](../adr/0015-claude-model-usage-refresh.md)). It runs
`agy usage --json`, the Antigravity CLI's command, which asks Google as the signed-in account and prints the quota; tokenmeter
reads the answer and keeps nothing of it but the quotas ([ADR 0022](../adr/0022-a-quota-from-a-command-and-the-group-of-a-window.md)).
The separate update check above is for tokenmeter versions, not quota data ([ADR 0001](../adr/0001-app-architecture.md),
[ADR 0002](../adr/0002-quota-model-and-data-sources.md)).

| Provider    | Quota (percent left, reset time)                                    | Tokens                          |
| ----------- | ------------------------------------------------------------------- | ------------------------------- |
| Claude      | `~/.tokenmeter/claude-statusline.json`, `~/.claude.json` for models | `~/.claude/projects/**/*.jsonl` |
| ChatGPT     | `~/.codex/sessions/**/rollout-*.jsonl`                              | the same Codex logs             |
| Antigravity | the answer of `agy usage --json`                                    | none: the CLI keeps no log      |

## Claude

**Quota.** Claude Code pipes a JSON document to its status-line command. When the API reports the
limits, it contains `rate_limits.five_hour` and `rate_limits.seven_day`, each with
`used_percentage` and `resets_at`. `scripts/claude-statusline.sh` saves that document to
`~/.tokenmeter/claude-statusline.json`, and the Claude entry of `providers.json` reads the two windows from it. See
[ADR 0002](../adr/0002-quota-model-and-data-sources.md). A document without `rate_limits`, or with it `null`, is
not saved: a session before its first answer would otherwise wipe the last reading of every other session.

Every session of an account writes that one file, and each sends the limits it got with its own last answer: a session
that is idle, or resumed and not yet answered, sends old ones again whenever it draws its status line (seen on 2026-12-09
with Claude Code 2.1.340: a session resumed twelve hours before, with no answer since, wrote 26% over the 40% of a session
at work). So the script lets a session replace what another wrote only when its `cost.total_api_duration_ms` is above 0
and differs from the one of its last write, kept in `~/.tokenmeter/claude-statusline.sessions/<session_id>`; with no
new answer it rewrites the file only when the file is its own. A lower figure that comes with a new answer is written:
a provider can lower a limit. A note of a session not written for 30 days is removed. A document without a session or
that figure is saved as before.

The file is only rewritten while a Claude Code session is rendering its status line. Between
sessions the last values stay, and the panel shows how old they are.

**Tokens.** Each assistant message in the transcripts carries a `usage` object. A streamed
message is logged several times with growing counts, so only the last entry per message is kept.

## ChatGPT

ChatGPT's plan limits are read from the **Codex CLI** logs, so only Codex use is seen. Each
`token_count` event carries cumulative counters and, when the service reports it, a `rate_limits`
object with a `primary` window (300 minutes, the 5h window) and a `secondary` window (10080
minutes, the weekly one). Cumulative counters are turned into per-event deltas, and the latest
value of each window is kept.

`rate_limits` is `null` in many events, and some carry a different `limit_id` with no windows; those
are skipped.

## Antigravity

**Quota.** The Antigravity CLI, `agy`, answers `agy usage --json` with one object: under `command.data.groups[]` a group for
each family of models, named as Google names it ("Gemini Models"), and under each group `buckets[]`, each with a `window`
(`weekly` was seen; the five-hour word was not), a `remaining_fraction` from 0 to 1 and a `reset_time` in ISO 8601 (seen on
2026-12-17 with version 1.5.32; the shape is not documented, so it is read tolerantly: a bucket without a fraction has no
quota, a group without buckets is left out). A group has no id: its name is the key the app keeps it under. The app runs the
command every ten minutes in the background and when the person refreshes, never twice in a minute, through the fill of
[ADR 0021](../adr/0021-how-the-facts-get-in.md), the first that is built. There is no file between two runs: the reading is
held in memory beside the collector, written to the store as history, and lost at relaunch until the next run. A group of
models is a dimension of a window: the card draws a section for each, the store keeps a reading under its group, the stats
count each group's windows, the widget shows one group ([ADR 0022](../adr/0022-a-quota-from-a-command-and-the-group-of-a-window.md)).

The command is not available with a Gemini API key login, and with no network it exits 1 and prints nothing: the card then
keeps the last reading, old, or says why there is none. The login's email comes from `agy login --status`, asked when the
Accounts tab shows. The CLI reads its own credentials; tokenmeter never does.

**Tokens.** None. The CLI keeps no readable log, so the card counts nothing and the stats say so.

## What is not seen

- Use on claude.ai or chatgpt.com, in the web or desktop apps: there is no local trace of it.
  Token counts therefore undercount your real use, and so can the quota between sessions.
- Any other Claude Code or Codex installation on another machine.

## What the app keeps

The logs are not the only past. The CLIs prune theirs, and Claude's quota percentage is in none of them, so the app writes what
it sees into a small SQLite file, `~/Library/Application Support/TokenMeter/usage.sqlite`
([ADR 0010](../adr/0010-the-usage-store.md)), and the stats are drawn from that file only.

| Fact    | Holds                                                                                                                                                               | Comes from                                                                                                          |
| :------ | :------------------------------------------------------------------------------------------------------------------------------------------------------------------ | :------------------------------------------------------------------------------------------------------------------ |
| Message | provider, a key that is unique for the provider, time, the model when the log says it, four counts                                                                  | the usage lines of the logs, with the same `dedupeBy` as the bars                                                   |
| Reading | provider, window length, what it applies to, its group of models, time of reset, when its part began, the highest percentage seen, first and last time seen, source | the windows a log reported (Codex), the status line and usage copy of Claude, and the answer of the Antigravity CLI |

A window has one part, and one more for each early reset: a reading seen after the last one of the window's latest part, at least
5 points under its highest, starts a part from the time it was seen; any other reading joins the part open when it was seen
([ADR 0019](../adr/0019-a-window-can-reset-early.md)). The stats show a window by its last part and count the use of all of them. A part
is a reset once it has lasted an hour: before that, a reading back above the part before less 5 points joins the two again, because
the drop was an old figure and not a reset ([ADR 0020](../adr/0020-an-early-reset-is-confirmed.md)).

Both are inserted under their key and ignored when present, so a second read, a restart or another copy of the app adds nothing,
and a reading keeps the highest percentage because a window's percentage does not go down. Nothing derived and nothing estimated is
stored.

How far back it goes is what the logs still hold the first time the app runs this version, and from then on what the app saw.
On the author's Mac, on 2026-11-02, Claude's logs went back to 2026-07-10 (81,929 messages, with the model on each) and Codex's to
2026-10-26 (2,435 messages, the model taken from the line that opens each turn). Claude's quota was kept from that day only.

The first pass reads every log file once: 1,304 files, 7.4 GB, about 95 seconds of one core, off the main thread, with the
memory of the app staying around 240 MB because a file is read in chunks and each line is decoded in a pool of its own. The
passes after it look back two days and read only the bytes added.

## Why not ask the providers

Calling the OAuth usage endpoint with the token Claude Code keeps in the Keychain would keep the
numbers fresh, but it means a background app handling a credential and an undocumented API. It was
rejected in [ADR 0001](../adr/0001-app-architecture.md); it would need its own
decision to revisit.

## How often it reads

The app re-reads every 60 seconds and whenever the panel opens. Reading is incremental: each log
file is parsed once and only the bytes added since are read afterwards
([ADR 0001](../adr/0001-app-architecture.md)). The first read after launch scans a week of
logs and took about 9 seconds for 7.5 GB; it runs off the main thread. The history is read by an ingestor with sources of
its own, after the snapshot, so the panel never waits for it (see above). The Antigravity CLI is asked every ten minutes, and
on refresh, never twice in a minute.

## Related

- [Enable the Claude Quota](../use/enable-claude-quota.md)
- [Reading the Bars](../use/bars.md)
