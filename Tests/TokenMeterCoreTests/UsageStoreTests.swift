import SQLite3
import XCTest
@testable import TokenMeterCore

final class UsageStoreTests: XCTestCase {
    private let claude = Provider.claude
    private let chatgpt = Provider.chatgpt
    private let day: TimeInterval = 86_400

    private func fileURL(_ name: String = "usage.sqlite") throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder.appendingPathComponent("a/b").appendingPathComponent(name)
    }

    private func message(_ key: String, at seconds: TimeInterval = 1_000, model: String? = "fable", output: Int = 10,
                         provider: Provider = .claude) -> UsageStore.Message {
        UsageStore.Message(provider: provider, key: key, at: Date(timeIntervalSince1970: seconds), model: model,
                           tokens: TokenCounts(input: 1, output: output, cacheRead: 100, cacheWrite: 5))
    }

    private func reading(percent: Double, resets: TimeInterval = 7 * 86_400, first: TimeInterval? = nil,
                         last: TimeInterval? = nil, source: String = "log", scope: String? = nil) -> UsageStore.Reading {
        UsageStore.Reading(provider: chatgpt, windowMinutes: 10_080, scope: scope, resetsAt: Date(timeIntervalSince1970: resets),
                           usedPercent: percent, firstObserved: first.map { Date(timeIntervalSince1970: $0) },
                           lastObserved: last.map { Date(timeIntervalSince1970: $0) }, source: source)
    }

    func testANewFileIsMadeWithItsFolderAndTheSchemaVersion() throws {
        let url = try fileURL()
        _ = try UsageStore(url: url)
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        var db: OpaquePointer?
        XCTAssertEqual(sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READONLY, nil), SQLITE_OK)
        defer { sqlite3_close(db) }
        var statement: OpaquePointer?
        XCTAssertEqual(sqlite3_prepare_v2(db, "PRAGMA user_version", -1, &statement, nil), SQLITE_OK)
        defer { sqlite3_finalize(statement) }
        XCTAssertEqual(sqlite3_step(statement), SQLITE_ROW)
        XCTAssertEqual(Int(sqlite3_column_int64(statement, 0)), UsageStore.schemaVersion)
    }

    func testAMessageWithTheSameKeyIsIgnored() throws {
        let store = try UsageStore(url: try fileURL())
        XCTAssertEqual(store.insert([message("a"), message("b")]), 2)
        XCTAssertEqual(store.insert([message("a", output: 999), message("c")]), 1, "a is there, c is new")
        XCTAssertEqual(store.messageCount(), 3)
        XCTAssertEqual(store.modelTotals(provider: claude).first?.output, 30, "the first a stays, the second is ignored")
    }

    func testTheSameKeyForAnotherProviderIsAnotherMessage() throws {
        let store = try UsageStore(url: try fileURL())
        store.insert([message("a"), message("a", provider: chatgpt)])
        XCTAssertEqual(store.messageCount(), 2)
        XCTAssertEqual(store.messageCount(provider: chatgpt), 1)
    }

    func testAReadingKeepsTheHighestPercentageAndTheFirstAndLastTimeSeen() throws {
        let store = try UsageStore(url: try fileURL())
        store.upsert([reading(percent: 40, first: 200, last: 300)])
        store.upsert([reading(percent: 70, first: 250, last: 500), reading(percent: 55, first: 100, last: 150, source: "live")])
        let stored = store.readings(provider: chatgpt)
        XCTAssertEqual(stored.count, 1)
        XCTAssertEqual(stored[0].usedPercent, 70, "a percentage does not go down: the highest is kept")
        XCTAssertEqual(stored[0].firstObserved, Date(timeIntervalSince1970: 100))
        XCTAssertEqual(stored[0].lastObserved, Date(timeIntervalSince1970: 500))
        XCTAssertEqual(stored[0].source, "log", "the first source stays")
    }

    func testAReadingWithNoTimeSeenTakesTheOneThatHas() throws {
        let store = try UsageStore(url: try fileURL())
        store.upsert([reading(percent: 10)])
        store.upsert([reading(percent: 20, first: 200, last: 300)])
        let stored = store.readings(provider: chatgpt)
        XCTAssertEqual(stored[0].firstObserved, Date(timeIntervalSince1970: 200))
        XCTAssertEqual(stored[0].lastObserved, Date(timeIntervalSince1970: 300))
    }

    func testTwoResetTimesWithinHalfAMinuteAreOneWindow() throws {
        let store = try UsageStore(url: try fileURL())
        store.upsert([reading(percent: 10, resets: 604_800.0), reading(percent: 30, resets: 604_800.4)])
        XCTAssertEqual(store.readings(provider: chatgpt).count, 1)
        store.upsert([reading(percent: 5, resets: 604_800.0 + 600)])
        XCTAssertEqual(store.readings(provider: chatgpt).count, 2, "ten minutes later is another window")
    }

    func testTheScopeOfALimitIsPartOfItsIdentity() throws {
        let store = try UsageStore(url: try fileURL())
        store.upsert([reading(percent: 10), reading(percent: 20, scope: "Fable")])
        let stored = store.readings(provider: chatgpt)
        XCTAssertEqual(stored.count, 2)
        XCTAssertEqual(Set(stored.map(\.scope)), [nil, "Fable"])
    }

    func testResetTimesEitherSideOfARoundingBoundaryAreOneWindow() throws {
        let store = try UsageStore(url: try fileURL())
        // 29 and 31 seconds past a minute: rounded to the minute they are two windows, and they are one.
        store.upsert([reading(percent: 47, resets: 604_800 + 29, first: 100, last: 200), reading(percent: 31, resets: 604_800 + 31, first: 50, last: 150)])
        let stored = store.readings(provider: chatgpt)
        XCTAssertEqual(stored.count, 1)
        XCTAssertEqual(stored[0].usedPercent, 47)
        XCTAssertEqual(stored[0].firstObserved, Date(timeIntervalSince1970: 50))
        XCTAssertEqual(stored[0].lastObserved, Date(timeIntervalSince1970: 200))
    }

    func testTheToleranceIsTwoMinutes() throws {
        let store = try UsageStore(url: try fileURL())
        store.upsert([reading(percent: 10, resets: 604_800), reading(percent: 20, resets: 604_800 + 119), reading(percent: 30, resets: 604_800 + 300)])
        XCTAssertEqual(store.readings(provider: chatgpt).map(\.usedPercent), [20, 30], "119 seconds is the same window, five minutes is not")
    }

    func testAFileOfTheFirstVersionHasItsSplitWindowsPutBackTogether() throws {
        let url = try fileURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var db: OpaquePointer?
        XCTAssertEqual(sqlite3_open(url.path, &db), SQLITE_OK)
        let sql = """
            CREATE TABLE messages(provider TEXT NOT NULL, key TEXT NOT NULL, at REAL NOT NULL, model TEXT, input INTEGER NOT NULL,
              output INTEGER NOT NULL, cache_read INTEGER NOT NULL, cache_write INTEGER NOT NULL, PRIMARY KEY(provider, key)) WITHOUT ROWID;
            CREATE TABLE readings(provider TEXT NOT NULL, window_minutes INTEGER NOT NULL, scope TEXT NOT NULL, resets_at INTEGER NOT NULL,
              used_percent REAL NOT NULL, first_observed REAL, last_observed REAL, source TEXT NOT NULL,
              PRIMARY KEY(provider, window_minutes, scope, resets_at)) WITHOUT ROWID;
            INSERT INTO readings VALUES('chatgpt', 10080, '', 604800, 47, 100, 200, 'log');
            INSERT INTO readings VALUES('chatgpt', 10080, '', 604860, 31, 50, 150, 'log');
            INSERT INTO readings VALUES('chatgpt', 10080, '', 1209600, 19, 300, 400, 'log');
            INSERT INTO readings VALUES('chatgpt', 300, '', 604800, 5, 10, 20, 'log');
            PRAGMA user_version = 1;
            """
        XCTAssertEqual(sqlite3_exec(db, sql, nil, nil, nil), SQLITE_OK)
        sqlite3_close(db)

        let store = try UsageStore(url: url)

        let weekly = store.readings(provider: chatgpt).filter { $0.windowMinutes == 10_080 }
        XCTAssertEqual(weekly.map(\.usedPercent), [47, 19], "the two that were one window are one, the other stays")
        XCTAssertEqual(weekly[0].firstObserved, Date(timeIntervalSince1970: 50))
        XCTAssertEqual(weekly[0].lastObserved, Date(timeIntervalSince1970: 200))
        XCTAssertEqual(store.readings(provider: chatgpt).filter { $0.windowMinutes == 300 }.count, 1, "another length is not merged")

        var raw: OpaquePointer?
        XCTAssertEqual(sqlite3_open_v2(url.path, &raw, SQLITE_OPEN_READONLY, nil), SQLITE_OK)
        defer { sqlite3_close(raw) }
        var statement: OpaquePointer?
        XCTAssertEqual(sqlite3_prepare_v2(raw, "PRAGMA user_version", -1, &statement, nil), SQLITE_OK)
        defer { sqlite3_finalize(statement) }
        XCTAssertEqual(sqlite3_step(statement), SQLITE_ROW)
        XCTAssertEqual(Int(sqlite3_column_int64(statement, 0)), UsageStore.schemaVersion)
    }

    func testWhenAProviderWasLastReadIsKeptForEachProvider() throws {
        let url = try fileURL()
        let store = try UsageStore(url: url)
        XCTAssertNil(store.lastIngest(provider: claude))
        store.setLastIngest(Date(timeIntervalSince1970: 1_000), provider: claude)
        store.setLastIngest(Date(timeIntervalSince1970: 2_000), provider: chatgpt)
        store.setLastIngest(Date(timeIntervalSince1970: 3_000), provider: claude)
        XCTAssertEqual(store.lastIngest(provider: claude), Date(timeIntervalSince1970: 3_000), "the later mark replaces the earlier")
        XCTAssertEqual(store.lastIngest(provider: chatgpt), Date(timeIntervalSince1970: 2_000))
        XCTAssertEqual(try UsageStore(url: url).lastIngest(provider: claude), Date(timeIntervalSince1970: 3_000), "kept across opens")
    }

    func testAFileOfVersionTwoGainsTheTableOfWhatWasLastRead() throws {
        let url = try fileURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var db: OpaquePointer?
        XCTAssertEqual(sqlite3_open(url.path, &db), SQLITE_OK)
        let sql = """
            CREATE TABLE messages(provider TEXT NOT NULL, key TEXT NOT NULL, at REAL NOT NULL, model TEXT, input INTEGER NOT NULL,
              output INTEGER NOT NULL, cache_read INTEGER NOT NULL, cache_write INTEGER NOT NULL, PRIMARY KEY(provider, key)) WITHOUT ROWID;
            CREATE TABLE readings(provider TEXT NOT NULL, window_minutes INTEGER NOT NULL, scope TEXT NOT NULL, resets_at INTEGER NOT NULL,
              used_percent REAL NOT NULL, first_observed REAL, last_observed REAL, source TEXT NOT NULL,
              PRIMARY KEY(provider, window_minutes, scope, resets_at)) WITHOUT ROWID;
            INSERT INTO messages VALUES('claude', 'k', 100, 'm', 1, 2, 3, 4);
            PRAGMA user_version = 2;
            """
        XCTAssertEqual(sqlite3_exec(db, sql, nil, nil, nil), SQLITE_OK)
        sqlite3_close(db)

        let store = try UsageStore(url: url)

        XCTAssertEqual(store.messageCount(), 1, "what was kept stays")
        XCTAssertNil(store.lastIngest(provider: claude), "and nothing says it was read, so the next pass reads everything once")
        store.setLastIngest(Date(timeIntervalSince1970: 5), provider: claude)
        XCTAssertEqual(store.lastIngest(provider: claude), Date(timeIntervalSince1970: 5))
    }

    func testClosingAndOpeningAgainKeepsEverything() throws {
        let url = try fileURL()
        do {
            let store = try UsageStore(url: url)
            store.insert([message("a")])
            store.upsert([reading(percent: 40)])
        }
        let again = try UsageStore(url: url)
        XCTAssertEqual(again.messageCount(), 1)
        XCTAssertEqual(again.readings(provider: chatgpt).first?.usedPercent, 40)
    }

    func testAFileThatIsNotADatabaseIsMadeAgainEmpty() throws {
        let url = try fileURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("this is not a database, just some text that is long enough to look like a file".utf8).write(to: url)
        let store = try UsageStore(url: url)
        XCTAssertEqual(store.messageCount(), 0)
        store.insert([message("a")])
        XCTAssertEqual(store.messageCount(), 1, "and it works")
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path + ".damaged"), "what was there is set aside, not thrown away")
    }

    func testAFileThatIsLockedByAnotherCopyIsNotWipedAndTheStoreIsRefused() throws {
        let url = try fileURL()
        do {
            let first = try UsageStore(url: url)
            first.insert([message("a")])
        }
        // Another process holds the file for longer than the store waits.
        var other: OpaquePointer?
        XCTAssertEqual(sqlite3_open(url.path, &other), SQLITE_OK)
        defer { sqlite3_close(other) }
        XCTAssertEqual(sqlite3_exec(other, "PRAGMA journal_mode=DELETE; BEGIN EXCLUSIVE;", nil, nil, nil), SQLITE_OK)
        let size = try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int
        XCTAssertThrowsError(try UsageStore(url: url, busyMilliseconds: 50))
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int, size, "the history is still there")
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path + ".damaged"))
        sqlite3_exec(other, "ROLLBACK;", nil, nil, nil)
        XCTAssertEqual(try UsageStore(url: url).messageCount(), 1, "and once the lock is gone, it opens with its history")
    }

    func testAFileFromANewerVersionIsRefusedAndLeftAlone() throws {
        let url = try fileURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var db: OpaquePointer?
        XCTAssertEqual(sqlite3_open(url.path, &db), SQLITE_OK)
        XCTAssertEqual(sqlite3_exec(db, "CREATE TABLE keep(x); PRAGMA user_version = 99;", nil, nil, nil), SQLITE_OK)
        sqlite3_close(db)
        XCTAssertThrowsError(try UsageStore(url: url))
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path), "it is not wiped")
    }

    func testTokensAreSummedForEachModelFromADateOn() throws {
        let store = try UsageStore(url: try fileURL())
        store.insert([message("a", at: 1_000, model: "fable", output: 10), message("b", at: 2_000, model: "fable", output: 20),
                      message("c", at: 3_000, model: "opus", output: 5), message("d", at: 4_000, model: nil, output: 1)])
        let all = Dictionary(uniqueKeysWithValues: store.modelTotals(provider: claude).map { ($0.model ?? "none", $0) })
        XCTAssertEqual(all["fable"]?.output, 30)
        XCTAssertEqual(all["fable"]?.messages, 2)
        XCTAssertEqual(all["opus"]?.output, 5)
        XCTAssertEqual(all["none"]?.output, 1, "a message with no model is its own group")
        let late = store.modelTotals(provider: claude, since: Date(timeIntervalSince1970: 2_500))
        XCTAssertEqual(Set(late.map { $0.model ?? "none" }), ["opus", "none"])
        XCTAssertEqual(store.oldest(provider: claude), Date(timeIntervalSince1970: 1_000))
        XCTAssertNil(store.oldest(provider: chatgpt))
    }

    func testTheQuotaIsKeptFromItsFirstReadingNotFromTheFirstMessage() throws {
        let store = try UsageStore(url: try fileURL())
        XCTAssertNil(store.oldestReading(provider: chatgpt))
        store.insert([message("a", at: 1_000, model: "fable", output: 10)])
        XCTAssertNil(store.oldestReading(provider: chatgpt), "tokens alone say nothing about the quota")
        store.upsert([reading(percent: 10, resets: 9_000, first: 5_000, last: 6_000),
                      reading(percent: 20, resets: 3_000, first: 2_000, last: 2_500), reading(percent: 30, resets: 20_000)])
        XCTAssertEqual(store.oldestReading(provider: chatgpt), Date(timeIntervalSince1970: 2_000))
        XCTAssertEqual(store.oldest(provider: claude), Date(timeIntervalSince1970: 1_000))
    }

    func testReadingsFromADateOnAreOldestFirst() throws {
        let store = try UsageStore(url: try fileURL())
        store.upsert([reading(percent: 1, resets: 3 * day), reading(percent: 2, resets: 1 * day), reading(percent: 3, resets: 2 * day)])
        XCTAssertEqual(store.readings(provider: chatgpt).map(\.usedPercent), [2, 3, 1])
        XCTAssertEqual(store.readings(provider: chatgpt, since: Date(timeIntervalSince1970: 1.5 * day)).map(\.usedPercent), [3, 1])
    }

    // MARK: An early reset (ADR 0019)

    func testAReadingFivePointsLowerSeenLaterStartsANewPart() throws {
        let store = try UsageStore(url: try fileURL())
        store.upsert([reading(percent: 60, first: 600, last: 600, source: "live")])
        store.upsert([reading(percent: 10, first: 1_200, last: 1_200, source: "live")])
        let stored = store.readings(provider: chatgpt)
        XCTAssertEqual(stored.map(\.usedPercent), [60, 10], "the week before the reset keeps its highest, the new part starts low")
        XCTAssertEqual(stored.map(\.startedAt), [nil, Date(timeIntervalSince1970: 1_200)])
    }

    func testADropOfLessThanFivePointsIsTheSamePart() throws {
        let store = try UsageStore(url: try fileURL())
        store.upsert([reading(percent: 60, first: 600, last: 600)])
        store.upsert([reading(percent: 55.5, first: 1_200, last: 1_200)])
        XCTAssertEqual(store.readings(provider: chatgpt).map(\.usedPercent), [60], "two sources can round apart")
    }

    func testALowerReadingSeenEarlierJoinsThePartItWasSeenIn() throws {
        let store = try UsageStore(url: try fileURL())
        store.upsert([reading(percent: 60, first: 600, last: 900)])
        store.upsert([reading(percent: 10, first: 300, last: 300)])
        let stored = store.readings(provider: chatgpt)
        XCTAssertEqual(stored.map(\.usedPercent), [60])
        XCTAssertEqual(stored[0].firstObserved, Date(timeIntervalSince1970: 300))
    }

    func testAReadingWithNoTimeNeverStartsAPart() throws {
        let store = try UsageStore(url: try fileURL())
        store.upsert([reading(percent: 60, first: 600, last: 600)])
        store.upsert([reading(percent: 10)])
        XCTAssertEqual(store.readings(provider: chatgpt).map(\.usedPercent), [60])
    }

    func testAReadingSeenBeforeTheResetGoesToTheFirstPart() throws {
        let store = try UsageStore(url: try fileURL())
        store.upsert([reading(percent: 60, first: 600, last: 600), reading(percent: 10, first: 1_200, last: 1_200)])
        store.upsert([reading(percent: 70, first: 900, last: 900), reading(percent: 15, first: 1_800, last: 1_800)])
        XCTAssertEqual(store.readings(provider: chatgpt).map(\.usedPercent), [70, 15])
    }

    func testASecondEarlyResetStartsAThirdPart() throws {
        let store = try UsageStore(url: try fileURL())
        store.upsert([reading(percent: 60, first: 600, last: 600)])
        store.upsert([reading(percent: 10, first: 1_200, last: 1_200)])
        store.upsert([reading(percent: 40, first: 1_800, last: 1_800)])
        store.upsert([reading(percent: 2, first: 2_400, last: 2_400)])
        XCTAssertEqual(store.readings(provider: chatgpt).map(\.usedPercent), [60, 40, 2])
    }

    func testTheSameReadingsTwiceChangeNothing() throws {
        let store = try UsageStore(url: try fileURL())
        let all = [reading(percent: 60, first: 600, last: 600), reading(percent: 10, first: 1_200, last: 1_200),
                   reading(percent: 12, first: 1_500, last: 1_500)]
        store.upsert(all)
        let once = store.readings(provider: chatgpt)
        store.upsert(all)
        XCTAssertEqual(store.readings(provider: chatgpt), once)
        XCTAssertEqual(once.map(\.usedPercent), [60, 12])
    }

    func testAFileOfVersionThreeKeepsEachReadingAsTheFirstPartOfItsWindow() throws {
        let url = try fileURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var db: OpaquePointer?
        XCTAssertEqual(sqlite3_open(url.path, &db), SQLITE_OK)
        let sql = """
            CREATE TABLE messages(provider TEXT NOT NULL, key TEXT NOT NULL, at REAL NOT NULL, model TEXT, input INTEGER NOT NULL,
              output INTEGER NOT NULL, cache_read INTEGER NOT NULL, cache_write INTEGER NOT NULL, PRIMARY KEY(provider, key)) WITHOUT ROWID;
            CREATE TABLE readings(provider TEXT NOT NULL, window_minutes INTEGER NOT NULL, scope TEXT NOT NULL, resets_at INTEGER NOT NULL,
              used_percent REAL NOT NULL, first_observed REAL, last_observed REAL, source TEXT NOT NULL,
              PRIMARY KEY(provider, window_minutes, scope, resets_at)) WITHOUT ROWID;
            CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL) WITHOUT ROWID;
            INSERT INTO readings VALUES('chatgpt', 10080, '', 604800, 64, 100, 200, 'live');
            INSERT INTO readings VALUES('chatgpt', 10080, 'Fable', 604800, 100, 100, 200, 'live');
            PRAGMA user_version = 3;
            """
        XCTAssertEqual(sqlite3_exec(db, sql, nil, nil, nil), SQLITE_OK)
        sqlite3_close(db)

        let store = try UsageStore(url: url)
        let stored = store.readings(provider: chatgpt)
        XCTAssertEqual(stored.map(\.usedPercent), [64, 100], "every reading stays, with its figure")
        XCTAssertEqual(stored.map(\.startedAt), [nil, nil], "as the first part of its window")
        XCTAssertEqual(stored.map(\.scope), [nil, "Fable"])
        store.upsert([reading(percent: 10, first: 300, last: 300)])
        XCTAssertEqual(store.readings(provider: chatgpt).filter { $0.scope == nil }.map(\.usedPercent), [64, 10],
                       "and an early reset after the update starts a part")
    }

    // MARK: A drop that was not a reset (ADR 0020)

    func testAPartThatComesBackWithinTheHourJoinsThePartBefore() throws {
        let store = try UsageStore(url: try fileURL())
        store.upsert([reading(percent: 40, first: 600, last: 600, source: "live")])
        store.upsert([reading(percent: 26, first: 1_200, last: 1_200, source: "live")])
        XCTAssertEqual(store.readings(provider: chatgpt).map(\.usedPercent), [40, 26], "a part while it lasts")
        store.upsert([reading(percent: 41, first: 1_260, last: 1_260, source: "live")])
        let stored = store.readings(provider: chatgpt)
        XCTAssertEqual(stored.map(\.usedPercent), [41], "an old figure sent again, then the real one: one part")
        XCTAssertEqual(stored.map(\.startedAt), [nil])
        XCTAssertEqual(stored[0].firstObserved, Date(timeIntervalSince1970: 600))
        XCTAssertEqual(stored[0].lastObserved, Date(timeIntervalSince1970: 1_260))
    }

    func testAPartStillLowWithinTheHourStays() throws {
        let store = try UsageStore(url: try fileURL())
        store.upsert([reading(percent: 40, first: 600, last: 600)])
        store.upsert([reading(percent: 26, first: 1_200, last: 1_200)])
        store.upsert([reading(percent: 35, first: 1_500, last: 1_500)])
        XCTAssertEqual(store.readings(provider: chatgpt).map(\.usedPercent), [40, 35], "35 is still 5 points under 40")
    }

    func testAPartThatComesBackAfterTheHourIsAReset() throws {
        let store = try UsageStore(url: try fileURL())
        store.upsert([reading(percent: 64, first: 600, last: 600)])
        store.upsert([reading(percent: 10, first: 1_200, last: 1_200)])
        store.upsert([reading(percent: 66, first: 1_200 + 3_660, last: 1_200 + 3_660)])
        XCTAssertEqual(store.readings(provider: chatgpt).map(\.usedPercent), [64, 66])
    }

    // MARK: ADR 0022: a reading belongs to a group

    func testTwoGroupsOfTheSameLengthAndResetAreTwoReadings() throws {
        let store = try UsageStore(url: try fileURL())
        let gemini = UsageStore.Reading(provider: Provider(rawValue: "antigravity"), windowMinutes: 10_080, group: "Gemini Models",
                                        resetsAt: Date(timeIntervalSince1970: 7 * day), usedPercent: 37,
                                        firstObserved: Date(timeIntervalSince1970: 100), lastObserved: Date(timeIntervalSince1970: 100),
                                        source: "live")
        let claude = UsageStore.Reading(provider: Provider(rawValue: "antigravity"), windowMinutes: 10_080, group: "Claude and GPT Models",
                                        resetsAt: Date(timeIntervalSince1970: 7 * day), usedPercent: 80,
                                        firstObserved: Date(timeIntervalSince1970: 100), lastObserved: Date(timeIntervalSince1970: 100),
                                        source: "live")
        let whole = UsageStore.Reading(provider: Provider(rawValue: "antigravity"), windowMinutes: 10_080,
                                       resetsAt: Date(timeIntervalSince1970: 7 * day), usedPercent: 5, source: "live")
        store.upsert([gemini, claude, whole])
        let stored = store.readings(provider: Provider(rawValue: "antigravity"))
        XCTAssertEqual(stored.map(\.group), [nil, "Claude and GPT Models", "Gemini Models"], "the whole first, then the groups by name")
        XCTAssertEqual(stored.map(\.usedPercent), [5, 80, 37])

        store.upsert([UsageStore.Reading(provider: Provider(rawValue: "antigravity"), windowMinutes: 10_080, group: "Gemini Models",
                                         resetsAt: Date(timeIntervalSince1970: 7 * day + 30), usedPercent: 41,
                                         firstObserved: Date(timeIntervalSince1970: 700), lastObserved: Date(timeIntervalSince1970: 700),
                                         source: "live")])
        let again = store.readings(provider: Provider(rawValue: "antigravity"))
        XCTAssertEqual(again.count, 3, "a reset a few seconds off is the same window of its group")
        XCTAssertEqual(again.first { $0.group == "Gemini Models" }?.usedPercent, 41)
        XCTAssertEqual(again.first { $0.group == "Claude and GPT Models" }?.usedPercent, 80, "the other group is not touched")
    }

    func testAFileOfVersionFiveGainsTheGroupAndKeepsItsRowsAndParts() throws {
        let url = try fileURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var db: OpaquePointer?
        XCTAssertEqual(sqlite3_open(url.path, &db), SQLITE_OK)
        let day = 86_400
        let sql = """
            CREATE TABLE messages(provider TEXT NOT NULL, key TEXT NOT NULL, at REAL NOT NULL, model TEXT, input INTEGER NOT NULL,
              output INTEGER NOT NULL, cache_read INTEGER NOT NULL, cache_write INTEGER NOT NULL, PRIMARY KEY(provider, key)) WITHOUT ROWID;
            CREATE TABLE readings(provider TEXT NOT NULL, window_minutes INTEGER NOT NULL, scope TEXT NOT NULL, resets_at INTEGER NOT NULL,
              started_at INTEGER NOT NULL DEFAULT 0, used_percent REAL NOT NULL, first_observed REAL, last_observed REAL,
              source TEXT NOT NULL, PRIMARY KEY(provider, window_minutes, scope, resets_at, started_at)) WITHOUT ROWID;
            CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL) WITHOUT ROWID;
            INSERT INTO messages VALUES('claude', 'm1', 100, 'fable', 1, 2, 3, 4);
            INSERT INTO readings VALUES('chatgpt', 10080, '', \(7 * day), 0, 64, 100, \(2 * day), 'live');
            INSERT INTO readings VALUES('chatgpt', 10080, '', \(7 * day), \(4 * day), 80, \(4 * day), \(6 * day), 'live');
            INSERT INTO readings VALUES('chatgpt', 10080, 'Fable', \(7 * day), 0, 100, 100, \(2 * day), 'log');
            INSERT INTO meta VALUES('last_ingest.chatgpt', '12345');
            PRAGMA user_version = 5;
            """
        XCTAssertEqual(sqlite3_exec(db, sql, nil, nil, nil), SQLITE_OK)
        sqlite3_close(db)

        let store = try UsageStore(url: url)
        let stored = store.readings(provider: chatgpt)
        XCTAssertEqual(stored.map(\.usedPercent), [64, 100, 80])
        XCTAssertEqual(stored.map(\.group), [nil, nil, nil], "every reading of before is the provider's as a whole")
        XCTAssertEqual(stored.map(\.startedAt), [nil, nil, Date(timeIntervalSince1970: TimeInterval(4 * day))], "the parts stay")
        XCTAssertEqual(stored.map(\.source), ["live", "log", "live"])
        XCTAssertEqual(stored.map(\.scope), [nil, "Fable", nil])
        XCTAssertEqual(store.messageCount(), 1)
        XCTAssertEqual(store.lastIngest(provider: chatgpt), Date(timeIntervalSince1970: 12345))
        XCTAssertEqual(try UsageStore.readOnly(url: url).readings(provider: chatgpt).count, 3, "and the file is of this version")
        // The grouped key is in use: a reading of a group of the same window is a row of its own.
        store.upsert([UsageStore.Reading(provider: chatgpt, windowMinutes: 10_080, group: "G", resetsAt: Date(timeIntervalSince1970: TimeInterval(7 * day)),
                                         usedPercent: 10, source: "live")])
        XCTAssertEqual(store.readings(provider: chatgpt).count, 4)
    }

    func testAFileOfVersionFourPutsTheFalsePartsOfAWindowBackTogether() throws {
        let url = try fileURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var db: OpaquePointer?
        XCTAssertEqual(sqlite3_open(url.path, &db), SQLITE_OK)
        let day = 86_400
        let sql = """
            CREATE TABLE messages(provider TEXT NOT NULL, key TEXT NOT NULL, at REAL NOT NULL, model TEXT, input INTEGER NOT NULL,
              output INTEGER NOT NULL, cache_read INTEGER NOT NULL, cache_write INTEGER NOT NULL, PRIMARY KEY(provider, key)) WITHOUT ROWID;
            CREATE TABLE readings(provider TEXT NOT NULL, window_minutes INTEGER NOT NULL, scope TEXT NOT NULL, resets_at INTEGER NOT NULL,
              started_at INTEGER NOT NULL DEFAULT 0, used_percent REAL NOT NULL, first_observed REAL, last_observed REAL,
              source TEXT NOT NULL, PRIMARY KEY(provider, window_minutes, scope, resets_at, started_at)) WITHOUT ROWID;
            CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL) WITHOUT ROWID;
            INSERT INTO readings VALUES('chatgpt', 10080, '', \(7 * day), 0, 64, 100, \(2 * day), 'live');
            INSERT INTO readings VALUES('chatgpt', 10080, '', \(7 * day), \(2 * day), 40, \(2 * day), \(3 * day), 'live');
            INSERT INTO readings VALUES('chatgpt', 10080, '', \(7 * day), \(3 * day), 45, \(3 * day), \(4 * day), 'live');
            INSERT INTO readings VALUES('chatgpt', 10080, '', \(7 * day), \(4 * day), 80, \(4 * day), \(6 * day), 'live');
            INSERT INTO readings VALUES('chatgpt', 10080, '', \(7 * day), \(6 * day), 70, \(6 * day), \(6 * day), 'live');
            INSERT INTO readings VALUES('chatgpt', 10080, '', \(14 * day), 0, 34, \(7 * day), \(8 * day), 'live');
            INSERT INTO readings VALUES('chatgpt', 10080, '', \(14 * day), \(8 * day), 38, \(8 * day), \(8 * day + 600), 'live');
            INSERT INTO readings VALUES('chatgpt', 10080, '', \(14 * day), \(8 * day + 660), 40, \(8 * day + 660), \(9 * day), 'live');
            INSERT INTO readings VALUES('chatgpt', 10080, 'Fable', \(7 * day), 0, 100, 100, \(2 * day), 'live');
            INSERT INTO readings VALUES('chatgpt', 10080, 'Fable', \(7 * day), \(2 * day), 100, \(2 * day), \(6 * day), 'live');
            PRAGMA user_version = 4;
            """
        XCTAssertEqual(sqlite3_exec(db, sql, nil, nil, nil), SQLITE_OK)
        sqlite3_close(db)

        let store = try UsageStore(url: url)
        let stored = store.readings(provider: chatgpt)
        let week = stored.filter { $0.scope == nil && $0.resetsAt == Date(timeIntervalSince1970: TimeInterval(7 * day)) }
        XCTAssertEqual(week.map(\.usedPercent), [64, 80], "the reset stays, the drops after it and the single reading join")
        XCTAssertEqual(week.map(\.startedAt), [nil, Date(timeIntervalSince1970: TimeInterval(2 * day))])
        XCTAssertEqual(week.last?.lastObserved, Date(timeIntervalSince1970: TimeInterval(6 * day)))
        let next = stored.filter { $0.scope == nil && $0.resetsAt == Date(timeIntervalSince1970: TimeInterval(14 * day)) }
        XCTAssertEqual(next.map(\.usedPercent), [40], "a week of false parts is one part with its highest")
        XCTAssertEqual(stored.filter { $0.scope == "Fable" }.map(\.usedPercent), [100, 100], "a scoped limit is left as it is")
        XCTAssertEqual(try UsageStore.readOnly(url: url).readings(provider: chatgpt).count, stored.count, "and the file is of this version")
    }
}
