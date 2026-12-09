# Record of the reviews of ADR 0021

The artefact is `docs/adr/0021-how-the-facts-get-in.md`. Revision 1 was written on 2026-12-09 and read the same day by two
readers with an empty context; revision 2 is the result. Fabio read revision 2 the same day and found the interface that
unifies the roads missing; revision 3 put it back as `Fill` and was read by two new readers; revision 4 is the result.

## 2026-12-09-0021-how-the-facts-get-in-adversarial-r1.md

| #   | Disposition | Note                                                                                                                                                                                                                                    |
| :-- | :---------- | :-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | accepted    | ADR 0014 says `~` keeps its meaning and `home` serves the integration. Revision 2: `~` is the person's home, `Places` holds no accounts.                                                                                                |
| 2   | accepted    | The move of the process and "the tests as they are" contradict each other. The move is out of the decision; the tests are 10, not 12 (counted with `grep -c "func test"`; the review said twelve).                                      |
| 3   | accepted    | Sources are read every 60 seconds and ADR 0001 excludes polling. The API sentence is gone; a reading that is not a file is listed as a provider's action, not decided.                                                                  |
| 4   | accepted    | `read(since:)` cannot say it failed. The claim "shaped so that it can exist" is deleted; the missing failure route is named under what is not decided.                                                                                  |
| 5   | accepted    | `places.use(_:)` is removed. Paths handed to another program are listed under what `Places` does not govern.                                                                                                                            |
| 6   | accepted    | The reads outside the five places are real (`ProjectStatusLines`, `locate`, `AccountFolders`, the bundle). Listed in a section of their own.                                                                                            |
| 7   | accepted    | `Abilities` is out of the decision. ADR 0017 confirms the app installs nothing; the login item was missing.                                                                                                                             |
| 8   | accepted    | The probe is a root and `Meter` hands the value to views and detached work. Three roots; the App Group stays a static outside `Places`.                                                                                                 |
| 9   | accepted    | `DirectPlaces(home:)`, with the configuration file and the store's folder givable apart.                                                                                                                                                |
| 10  | accepted    | The capabilities ADR is cited as it is: on its branch, "accepted (2026-11-22)", numbered 0018. The double decision is gone with the process move.                                                                                       |
| 11  | settled     | Fetched: `grep -rlE "(home\|userHome): URL" Sources App` gives 12 files, not 17; the review counted files that only forward the value. Fifteen files name the home, 12 take it as a parameter, 12 test files follow. Two runs, not one. |
| 12  | accepted    | One decision is kept, `Places`.                                                                                                                                                                                                         |
| 13  | accepted    | The reason against the compile-time switch is rewritten; what is linked and entitled is said to differ between targets anyway.                                                                                                          |
| 14  | accepted    | The list of what is written is a table with who writes each item.                                                                                                                                                                       |

The review turned an ADR of three decisions into one. It found the two contradictions that would have failed at the first
commit (the process move against the tests, `~` against ADR 0014) and the dependency on an ADR that is not on `main`.

## 2026-12-09-0021-how-the-facts-get-in-sandbox-r1.md

| #   | Disposition | Note                                                                                                                                                                                                                                                 |
| :-- | :---------- | :--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | reduced     | What survives: the claim is deleted and the needs the reviewer names are listed as unknown. The behaviour of security-scoped access is from the reviewer's memory and was not fetched; a probe is asked for instead of a design.                     |
| 2   | reduced     | `~/.claude.json` is in the home, read from `DefaultProviders.swift`: true, and listed. That a file grant does not survive a rename is the reviewer's memory, not fetched.                                                                            |
| 3   | reduced     | The code reads the real Application Support (`main.swift:54,61`): true. What a sandboxed tool sees is not fetched. Listed under two builds side by side.                                                                                             |
| 4   | accepted    | Same as adversarial 8: three roots, the App Group outside `Places`.                                                                                                                                                                                  |
| 5   | accepted    | Same as adversarial 2.                                                                                                                                                                                                                               |
| 6   | accepted    | Linking Sparkle and the entitlements are target differences; said so. That App Review rejects a bundle containing Sparkle is the reviewer's memory, not fetched, and the ADR does not state it.                                                      |
| 7   | reduced     | The login item registered on first run without a question is in the code (`LaunchAtLogin.enableOnFirstRun`) and is listed with 2.4.5(iii); 2.5.2 and 5.1 are added. The quarantine of a script written in the sandbox is not fetched and not stated. |
| 8   | reduced     | `AccountSheet.choose()` keeps a string and `Meter.tilde` compares with the home: true. Listed as "a record of grants beside `providers.json`"; the life of an Open panel's grant is not fetched.                                                     |
| 9   | accepted    | The sentence is rewritten: the app would seed its files in the container and say each tool is not found. That the APIs return container paths stays the reviewer's memory and the ADR says "would".                                                  |
| 10  | accepted    | Same as adversarial 7: the app shows a line, it installs nothing.                                                                                                                                                                                    |
| 11  | reduced     | Two hosts writing one App Group is a fair question for two builds; listed as not decided. The path of the group for a sandboxed host is not fetched.                                                                                                 |
| 12  | accepted    | Same as adversarial 14.                                                                                                                                                                                                                              |

The second reader agreed with the first on four findings without having seen it. Its own contribution is the list of what
access to granted folders would need, which revision 2 records as unknown: everything it says of the sandbox's behaviour is
marked by the reader itself as memory of Apple's documentation, and none of it was fetched (the pages did not load for this
session's fetches either).

## Revision 3: dispositions of revision 1 that it reopened

Revision 3 was written on the author's request, not on a finding. It went against four dispositions above, and revision 4
answers each:

| Review, #      | Was                                         | Now                                                                                                                           |
| :------------- | :------------------------------------------ | :---------------------------------------------------------------------------------------------------------------------------- |
| adversarial 3  | a reading that is not a file is not decided | decided as a rule, held in memory beside the snapshot; no fill built here returns one                                         |
| adversarial 10 | the process move is gone                    | unchanged: the process stays in the core                                                                                      |
| adversarial 12 | one decision is kept, `Places`              | reopened by Fabio: `Fill`, the rule on reaching a provider and `Places` are decided together, in three steps with a plan each |
| sandbox 1      | "shaped so that it can exist" is deleted    | revision 3 brought it back in a table row; revision 4 deletes it again: `Places` as built here holds no grant                 |

## 2026-12-09-0021-how-the-facts-get-in-adversarial-r3.md

| #   | Disposition | Note                                                                                                                                                                                                                                                                   |
| :-- | :---------- | :--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | accepted    | One verdict could not describe a fill of several files. `FillResult` carries the reading, the outcome and the parts not read; the ingestor marks an entry by its logs; an entry with nothing is drawn from the empty reading. The self-contradicting sentence is gone. |
| 2   | accepted    | `FillRequest` is defined (`since`, `now`, `asked`). Each consumer has fills of its own, as ADR 0010 has sources; the outcome kept is the collector's.                                                                                                                  |
| 3   | accepted    | ADR 0010 and ADR 0019 keep the store out of the card. A reading that is not from a file is held in memory by what builds the snapshot; the store gets it as history.                                                                                                   |
| 4   | accepted    | "Is kept" was false: ADR 0001 names `claude -p` on a timer. The rule is restated as a revision of ADR 0001 with the three limits of the replaced ADR, and the ADR says that a fill's schedule is self-declared.                                                        |
| 5   | accepted    | The switch reaches the rule through the integration, which is off when the switch is (`ClaudeIntegration.enabled`, read). The end of the default-folder run and a clock for each entry are stated as chosen changes.                                                   |
| 6   | accepted    | The steps say what each changes. Outcomes stay out of the snapshot and of the panel, as ADR 0015 decided.                                                                                                                                                              |
| 7   | accepted    | `updated` means an observation advanced; the reading is returned apart from the outcome; the schedule is an enum, so the intervals exist only for a `provider` fill.                                                                                                   |
| 8   | reduced     | "Every road the app runs by itself". The action is not defined as the review asked: road 3 stays in `MenuContent` and an action of an integration is listed as not decided, so ADR 0005 is not revised.                                                                |
| 9   | accepted    | The plan is withdrawn, what is kept, changed and not carried over is listed, and ADR 0019's sentence is amended. The branch and its file are left for Fabio to decide: no commit was made there.                                                                       |
| 10  | accepted    | The resolver returns `ProviderInfo` with the fills; `snapshot` and `ingest` become `async`; `architecture.md` and ADR 0010 are listed as revised. 53 calls of `read(since:)` and `.ingest(` counted with `grep -c` in `Tests/`; the review said 52.                    |
| 11  | accepted    | Read at `Meter.swift:580` and `SnapshotStore.swift`: the Context is corrected, the store's folder is given apart by the app, the preferences have a row.                                                                                                               |
| 12  | reduced     | The ADR is not split: Fabio asked for the interface in this one. What survives is the section above, and the sentence that accepting the ADR accepts the three steps.                                                                                                  |
| 13  | accepted    | One sentence in the Context: the setup of the status line stays the integration's work and is not a road.                                                                                                                                                              |

Revision 4 is this review's more than the other's: the result type with the reading apart from the outcome, the rule on
reaching a provider written as a revision of ADR 0001, the withdrawal of the capabilities plan and the two changes for a
person with an unusual file all come from it.

## 2026-12-09-0021-how-the-facts-get-in-sandbox-r3.md

| #   | Disposition | Note                                                                                                                                                                                                                                                                                          |
| :-- | :---------- | :-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | accepted    | Same as adversarial 2: the request is defined and each consumer has its fills, made again when `providers.json` is read again.                                                                                                                                                                |
| 2   | accepted    | Same as adversarial 3, with this review's fix: in memory, lost at a relaunch, the store as history only.                                                                                                                                                                                      |
| 3   | accepted    | The row no longer says `Places` holds grants: where grants live is not decided, and the section on granted folders says `Places` as built holds none.                                                                                                                                         |
| 4   | accepted    | Same as adversarial 1. The collector keeps no last reading: the fill of the files hands its reading back at every run, so there is nothing to keep.                                                                                                                                           |
| 5   | reduced     | Accepted: the switch through the integration, last-run and in-progress in memory stamped at the start, a relaunch that runs at once, one integration's fills one after the other, the rule ending a long run, "asks" as the panel's Refresh. Left to the plan: after how long a run is ended. |
| 6   | accepted    | Same as adversarial 6: the outcome of the `/usage` fill goes to the log and is not said.                                                                                                                                                                                                      |
| 7   | accepted    | Same as adversarial 4; ADR 0001 is among the ADRs revised.                                                                                                                                                                                                                                    |
| 8   | accepted    | One ordinary pass, not a request, together with others asked for meanwhile, after the pass in progress.                                                                                                                                                                                       |
| 9   | reduced     | Accepted: `fill` wraps the synchronous read, the ingestor runs one pass at a time, the rule ends a long run. Left to the plan: on which executor the fills of files run and how the ingestor is serialised. The statement on `NSLock` in Swift 6 is the reader's memory and was not checked.  |
| 10  | accepted    | The universal negative is now what was read and when, for a hosted API; the Codex App Server is named as a different thing; the row no longer fixes "on request only".                                                                                                                        |
| 11  | accepted    | The section "Revision 3" above.                                                                                                                                                                                                                                                               |
| 12  | accepted    | Same as adversarial 11; both credential files are named.                                                                                                                                                                                                                                      |

The two readers agreed on eight findings without having seen each other. This one's own are the single pass after a tool
rewrote its files, the conditions a static schedule could not carry, and the table row that promised grants in `Places`.
What it says of Swift 6, WidgetKit and the sandbox is marked by the reader as memory, and none of it was fetched.

The script counts no verdict in the two reviews of revision 3: they write the verdict as "(4) CONFIRMED" inside the paragraph,
as the brief asked, where the script looks for another shape. They are kept as they came.
