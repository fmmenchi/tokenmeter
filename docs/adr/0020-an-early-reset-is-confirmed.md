# ADR 0020 — An early reset is confirmed

Status: accepted (2026-12-09)

## Context

[ADR 0019](./0019-a-window-can-reset-early.md) starts a part of a window at every reading at least 5 points under the highest of
the latest part. It named the case it could not tell from a reset, a drop that is not one, as not seen.

It was seen on 2026-12-09. Every Claude Code session of an account writes the same status-line file, and each sends the limits it
holds: a session that is idle, or resumed and not yet answered, sends old ones again when it draws its status line. A session
resumed twelve hours before wrote 26% over the 40% a session at work had written a second earlier, and that session wrote 40%
again a second later. The store took each of these for a reset: the week in course held 33 parts where it had one, and the sum
the verdict reads was 1257%; the week before held 10, one of them the reset of 2026-12-03.

The status line script now keeps most of these out of the file (a session replaces another session's payload only after a new
answer of its own). The store cannot rest on that: the first write of an idle session after the script changes still passes, and
another provider or another source can send an old figure too.

## Decision

- **A part is a reset once it has lasted an hour** (`UsageStore.earlyResetConfirmedAfter`). Until then, a reading of the window
  seen in that hour, and back above the highest of the part before less 5 points, puts the two parts together again: one part,
  with the highest of the two, from the first time the earlier was seen to the last time the later was. An old figure is followed
  by the real one in seconds or minutes; a window that was reset does not climb back in an hour.
- **The rule that starts a part does not change.** A reading 5 points under is still a part at once, so the stats show a reset as
  soon as it is seen; what changes is that the part can be taken back for an hour.
- **The store's schema goes to version 5, and a file of version 4 is repaired once.** The time of each return was not kept, so
  the repair reads what is there: in a window with no scope, a part that reached the part before less 5 points, or that was seen
  for under an hour, joins the part before it. A scoped limit (a model's) comes from the account's own figures, which no session
  holds a copy of, and its parts are left as they are.

No decrease is refused: a lower figure is stored as it was, in a part of its own, and stays when it lasts.

## Consequences

- A session that sends old limits no longer multiplies a week: the dip is one part for at most the time until the next real
  reading, then none.
- A real reset of a window that was under 5 points, or that climbs back to where it was within an hour, is taken for a dip and
  its use before the reset is not added. The 5 hours can do this; the week has not the room to.
- An old figure that no real reading follows within the hour stays a part. With the script's rule this needs every other
  session to be silent for an hour after the one old write that passes.
- The repair can join a real reset to the part before it when the window climbed back within 5 points of where it stood and the
  limit has no scope. On the author's store it left the reset of 2026-12-03 in place (67% before, 82% after) and made the week in
  course one part; it was run on a copy before the update.
- Not verified: the same on a store of another person, and whether Codex sends old figures; its readings carry the time of the
  log line, not of the file.
