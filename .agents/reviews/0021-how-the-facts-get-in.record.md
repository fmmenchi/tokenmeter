# Record of the reviews of ADR 0021

The artefact is `docs/adr/0021-how-the-facts-get-in.md`. Revision 1 was written on 2026-12-09 and read the same day by two
readers with an empty context; revision 2 is the result.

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
