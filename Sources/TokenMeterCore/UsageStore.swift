import Foundation
import SQLite3

/// The facts the app has seen, kept in one small SQLite file (ADR 0010).
///
/// A fact is something measured or counted: a *message* with its tokens and, when the source says it, its model, or a *reading*
/// of a window's percentage. Nothing derived and nothing estimated is stored. Both kinds are inserted under a unique key and
/// ignored when present, so reading the same file twice changes nothing; a reading keeps the highest percentage, because a
/// window's percentage does not go down, except at an early reset, which starts a new part of the window (ADR 0019, 0020).
/// A reading belongs to a group of models when its provider has a window of each length for each group (ADR 0022).
///
/// One object serialises its calls, so a writer on a background queue and the panel reading do not meet.
public final class UsageStore: @unchecked Sendable {
    public static let schemaVersion = 6
    /// Two readings of the same window can name a reset time that differs by a second or two, and a rounding to the minute
    /// splits them when they fall either side of a boundary: those within this many seconds are one window. Different windows
    /// of one length are at least five hours apart.
    static let sameWindowWithin: Int64 = 120
    /// A reading this many points under the highest of the window's latest part, seen after it, is an early reset (ADR 0019).
    /// Less is the same part: two sources of one window can round a point apart.
    public static let earlyResetDrop = 5.0
    /// A part that began this many seconds ago or less is not yet a reset: a reading back within `earlyResetDrop` points of
    /// the part before puts the two together again, because the drop was an old figure and not a reset (ADR 0020).
    public static let earlyResetConfirmedAfter: TimeInterval = 3600

    public struct Message: Equatable, Sendable {
        public let provider: Provider
        /// Unique for the provider: reading the same line again is the same message.
        public let key: String
        public let at: Date
        public let model: String?
        public let tokens: TokenCounts

        public init(provider: Provider, key: String, at: Date, model: String?, tokens: TokenCounts) {
            self.provider = provider
            self.key = key
            self.at = at
            self.model = model
            self.tokens = tokens
        }
    }

    /// The highest percentage seen in one part of a window of one provider, from when it was first to when it was last seen. A
    /// window has one part, and one more for each early reset (ADR 0019).
    public struct Reading: Equatable, Sendable {
        public let provider: Provider
        public let windowMinutes: Int
        /// What the limit applies to when it is not the provider's own, such as a model.
        public let scope: String?
        /// The group of models the window is of, when the provider has one of each length for each group (ADR 0022).
        public let group: String?
        public let resetsAt: Date
        public let usedPercent: Double
        public let firstObserved: Date?
        public let lastObserved: Date?
        /// Where it came from, for example `log` or `live`. Not part of what makes a reading the same reading.
        public let source: String
        /// When the part began: nil for the first part of the window, the time of the early reset for a later one. The store sets
        /// it; what is upserted is placed by its time of observation.
        public let startedAt: Date?

        public init(provider: Provider, windowMinutes: Int, scope: String? = nil, group: String? = nil, resetsAt: Date,
                    usedPercent: Double, firstObserved: Date? = nil, lastObserved: Date? = nil, source: String,
                    startedAt: Date? = nil) {
            self.provider = provider
            self.windowMinutes = windowMinutes
            self.scope = scope
            self.group = group
            self.resetsAt = resetsAt
            self.usedPercent = usedPercent
            self.firstObserved = firstObserved
            self.lastObserved = lastObserved
            self.source = source
            self.startedAt = startedAt
        }
    }

    public struct ModelTotal: Equatable, Sendable {
        public let model: String?
        public let input: Int
        public let output: Int
        public let messages: Int
        /// Kept apart from the token figures, which leave the cache out; the cost counts it (ADR 0016).
        public var cacheRead = 0
        public var cacheWrite = 0
        /// Every message of this total had a prompt (input and both caches) over this many tokens: 0, 100K or 272K, the sizes above
        /// which a provider charges more (ADR 0016). Only `costTotals` sets it.
        public var promptOver = 0
    }

    public struct Failure: Error, Equatable, CustomStringConvertible {
        public let description: String
        /// True when SQLite says the file is not a database or is damaged: the only failure that makes a new file the answer.
        public let isDamage: Bool

        public init(description: String, isDamage: Bool = false) {
            self.description = description
            self.isDamage = isDamage
        }

        init(description: String, code: Int32) {
            self.init(description: description, isDamage: code == SQLITE_NOTADB || code == SQLITE_CORRUPT)
        }
    }

    public let url: URL
    private let busyMilliseconds: Int32
    private var db: OpaquePointer?
    private let lock = NSLock()
    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    /// Opens the file, making it and its folder when they are missing. A file that is not a database, or is damaged, is set aside
    /// as `usage.sqlite.damaged` and made again empty: the app, the snapshot and the widget do not depend on it. Any other failure
    /// (a lock held by another copy of the app, a full disk) leaves the file where it is and is thrown, because the history in it
    /// is fine. A file written by a newer version is left alone and refused.
    public convenience init(url: URL) throws {
        try self.init(url: url, busyMilliseconds: 5000)
    }

    /// How long a statement waits for a lock another copy of the app holds; a test makes it short.
    init(url: URL, busyMilliseconds: Int32) throws {
        self.url = url
        self.busyMilliseconds = busyMilliseconds
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        do {
            try open()
        } catch let failure as Failure where failure.isDamage {
            close()
            let aside = URL(fileURLWithPath: url.path + ".damaged")
            try? FileManager.default.removeItem(at: aside)
            try? FileManager.default.moveItem(at: url, to: aside)
            for suffix in ["-wal", "-shm"] { try? FileManager.default.removeItem(atPath: url.path + suffix) }
            try open()
        }
    }

    /// Opens an existing file to read it only, for the command (ADR 0017): it makes nothing, moves nothing and changes no schema.
    /// A missing file, one of another schema, or one it cannot read is thrown.
    public static func readOnly(url: URL) throws -> UsageStore {
        try UsageStore(readingOnly: url)
    }

    private init(readingOnly url: URL) throws {
        self.url = url
        busyMilliseconds = 2000
        let opened = sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX, nil)
        guard opened == SQLITE_OK else { throw Failure(description: "open: \(message)", code: opened) }
        sqlite3_busy_timeout(db, busyMilliseconds)
        let version = try scalarInt("PRAGMA user_version")
        guard version == Self.schemaVersion else { throw Failure(description: "schema \(version), expected \(Self.schemaVersion)") }
    }

    deinit { close() }

    private func close() {
        if let db { sqlite3_close(db) }
        db = nil
    }

    private func open() throws {
        let opened = sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil)
        guard opened == SQLITE_OK else { throw Failure(description: "open: \(message)", code: opened) }
        sqlite3_busy_timeout(db, busyMilliseconds)
        try exec("PRAGMA journal_mode=WAL")
        try exec("PRAGMA synchronous=NORMAL")
        // A file that is not a database fails on the first real statement.
        let version = try scalarInt("PRAGMA user_version")
        if version > Self.schemaVersion { throw Failure(description: "newer schema \(version)") }
        if version == 1 { mergeNearbyReadings() }
        if version == 0 {
            try exec("""
                CREATE TABLE IF NOT EXISTS messages(
                  provider TEXT NOT NULL, key TEXT NOT NULL, at REAL NOT NULL, model TEXT,
                  input INTEGER NOT NULL, output INTEGER NOT NULL, cache_read INTEGER NOT NULL, cache_write INTEGER NOT NULL,
                  PRIMARY KEY(provider, key)) WITHOUT ROWID;
                CREATE INDEX IF NOT EXISTS messages_by_time ON messages(provider, at);
                \(Self.readingsTable("readings"))
                CREATE TABLE IF NOT EXISTS meta(key TEXT PRIMARY KEY, value TEXT NOT NULL) WITHOUT ROWID;
                PRAGMA user_version = \(Self.schemaVersion);
                """)
        } else if version < 4 {
            // From a file of an earlier version: the table of what was last read, which that version did not have.
            try exec("CREATE TABLE IF NOT EXISTS meta(key TEXT PRIMARY KEY, value TEXT NOT NULL) WITHOUT ROWID")
            // Version 3 and before had one reading for each window: each becomes the first part of its window (ADR 0019).
            try exec("""
                BEGIN IMMEDIATE;
                \(Self.readingsTable("readings_parts"))
                INSERT INTO readings_parts(provider, window_minutes, scope, resets_at, started_at, used_percent, first_observed,
                                           last_observed, source)
                  SELECT provider, window_minutes, scope, resets_at, 0, used_percent, first_observed, last_observed, source FROM readings;
                DROP TABLE readings;
                ALTER TABLE readings_parts RENAME TO readings;
                PRAGMA user_version = \(Self.schemaVersion);
                COMMIT;
                """)
        } else if version == 4 {
            foldFalseParts()
            try addGroups()
        } else if version == 5 {
            try addGroups()
        }
    }

    /// The table of readings: a part of a window is named by its provider, length, scope, group, reset time and when it began,
    /// 0 for the first (ADR 0019, 0022).
    private static func readingsTable(_ name: String) -> String {
        """
        CREATE TABLE IF NOT EXISTS \(name)(
          provider TEXT NOT NULL, window_minutes INTEGER NOT NULL, scope TEXT NOT NULL, grp TEXT NOT NULL DEFAULT '',
          resets_at INTEGER NOT NULL, started_at INTEGER NOT NULL DEFAULT 0, used_percent REAL NOT NULL, first_observed REAL,
          last_observed REAL, source TEXT NOT NULL,
          PRIMARY KEY(provider, window_minutes, scope, grp, resets_at, started_at)) WITHOUT ROWID;
        """
    }

    /// Version 5 and before had no group: every reading becomes one of the provider as a whole, with the key the table has
    /// from now on (ADR 0022). The table is made again, because SQLite cannot add a column to a key.
    private func addGroups() throws {
        try exec("""
            BEGIN IMMEDIATE;
            \(Self.readingsTable("readings_grouped"))
            INSERT INTO readings_grouped(provider, window_minutes, scope, grp, resets_at, started_at, used_percent, first_observed,
                                         last_observed, source)
              SELECT provider, window_minutes, scope, '', resets_at, started_at, used_percent, first_observed, last_observed, source
              FROM readings;
            DROP TABLE readings;
            ALTER TABLE readings_grouped RENAME TO readings;
            PRAGMA user_version = \(Self.schemaVersion);
            COMMIT;
            """)
    }

    /// Version 4 started a part at every drop of `earlyResetDrop` points, and a Claude session that sent its old limits again
    /// made one each time (ADR 0020). This puts back together what the time of the return, which was not kept, cannot tell
    /// apart now: in a window with no scope, a part that reached the part before less `earlyResetDrop` points, or was seen for
    /// under `earlyResetConfirmedAfter`, joins it. A scoped limit comes from the account's own figures and is left as it is.
    private func foldFalseParts() {
        struct Row {
            let provider: String, window: Int64, resets: Int64, started: Int64
            var used: Double, first: Double?, last: Double?
        }
        let rows = rows("""
            SELECT provider, window_minutes, resets_at, started_at, used_percent, first_observed, last_observed FROM readings
            WHERE scope = '' ORDER BY provider, window_minutes, resets_at, started_at
            """) { statement -> Row in
            Row(provider: String(cString: sqlite3_column_text(statement, 0)), window: sqlite3_column_int64(statement, 1),
                resets: sqlite3_column_int64(statement, 2), started: sqlite3_column_int64(statement, 3),
                used: sqlite3_column_double(statement, 4), first: Self.date(statement, 5)?.timeIntervalSince1970,
                last: Self.date(statement, 6)?.timeIntervalSince1970)
        }
        transaction {
            var kept: Row?
            for row in rows {
                guard var before = kept, before.provider == row.provider, before.window == row.window,
                      before.resets == row.resets else {
                    kept = row
                    continue
                }
                let seenFor = row.first.flatMap { first in row.last.map { $0 - first } } ?? 0
                guard row.used > before.used - Self.earlyResetDrop || seenFor < Self.earlyResetConfirmedAfter else {
                    kept = row
                    continue
                }
                before.used = max(before.used, row.used)
                before.first = [before.first, row.first].compactMap { $0 }.min()
                before.last = [before.last, row.last].compactMap { $0 }.max()
                run("DELETE FROM readings WHERE provider = ? AND window_minutes = ? AND scope = '' AND resets_at = ? AND started_at = ?",
                    [row.provider, row.window, row.resets, row.started])
                run("""
                    UPDATE readings SET used_percent = ?, first_observed = ?, last_observed = ?
                    WHERE provider = ? AND window_minutes = ? AND scope = '' AND resets_at = ? AND started_at = ?
                    """, [before.used, before.first, before.last, before.provider, before.window, before.resets, before.started])
                kept = before
            }
        }
    }

    // MARK: What was last read

    /// When the last complete pass over a provider's files started, so the next launch reads only what changed since and not
    /// everything again; nil when none ever finished (ADR 0010).
    public func lastIngest(provider: Provider) -> Date? {
        lock.lock()
        defer { lock.unlock() }
        return rows("SELECT value FROM meta WHERE key = ?", binds: ["last_ingest." + provider.rawValue]) {
            Double(String(cString: sqlite3_column_text($0, 0))).map { Date(timeIntervalSince1970: $0) }
        }.first ?? nil
    }

    public func setLastIngest(_ date: Date, provider: Provider) {
        lock.lock()
        defer { lock.unlock() }
        run("INSERT INTO meta(key, value) VALUES(?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value",
            ["last_ingest." + provider.rawValue, String(date.timeIntervalSince1970)])
    }

    /// Version 1 keyed a window by its reset time rounded to the minute, which split one window into two when the time fell
    /// either side of a boundary. This puts them back together: the highest percentage, the first and the last time seen.
    private func mergeNearbyReadings() {
        struct Row {
            let provider: String, window: Int64, scope: String, resets: Int64
            let used: Double, first: Double?, last: Double?
        }
        let rows = rows("""
            SELECT provider, window_minutes, scope, resets_at, used_percent, first_observed, last_observed FROM readings
            ORDER BY provider, window_minutes, scope, resets_at
            """) { statement -> Row in
            Row(provider: String(cString: sqlite3_column_text(statement, 0)), window: sqlite3_column_int64(statement, 1),
                scope: String(cString: sqlite3_column_text(statement, 2)), resets: sqlite3_column_int64(statement, 3),
                used: sqlite3_column_double(statement, 4), first: Self.date(statement, 5)?.timeIntervalSince1970,
                last: Self.date(statement, 6)?.timeIntervalSince1970)
        }
        var groups: [[Row]] = []
        for row in rows {
            if let head = groups.last?.first, head.provider == row.provider, head.window == row.window, head.scope == row.scope,
               row.resets - head.resets <= Self.sameWindowWithin {
                groups[groups.count - 1].append(row)
            } else {
                groups.append([row])
            }
        }
        transaction {
            for group in groups where group.count > 1 {
                let head = group[0]
                for row in group.dropFirst() {
                    run("DELETE FROM readings WHERE provider = ? AND window_minutes = ? AND scope = ? AND resets_at = ?",
                        [head.provider, row.window, head.scope, row.resets])
                }
                let used = group.map(\.used).max() ?? head.used
                let first = group.compactMap(\.first).min()
                let last = group.compactMap(\.last).max()
                run("""
                    UPDATE readings SET used_percent = ?, first_observed = ?, last_observed = ?
                    WHERE provider = ? AND window_minutes = ? AND scope = ? AND resets_at = ?
                    """, [used, first, last, head.provider, head.window, head.scope, head.resets])
            }
        }
    }

    private func run(_ sql: String, _ values: [Any?]) {
        guard let statement = prepare(sql) else { return }
        defer { sqlite3_finalize(statement) }
        for (offset, value) in values.enumerated() {
            let index = Int32(offset + 1)
            switch value {
            case let text as String: sqlite3_bind_text(statement, index, text, -1, Self.transient)
            case let number as Int64: sqlite3_bind_int64(statement, index, number)
            case let number as Double: sqlite3_bind_double(statement, index, number)
            default: sqlite3_bind_null(statement, index)
            }
        }
        sqlite3_step(statement)
    }

    /// The reset time a window of this provider, length, scope and group already has within the tolerance of `resets`, if any.
    private func existingReset(_ provider: String, _ window: Int, _ scope: String, _ group: String, near resets: Int64) -> Int64? {
        rows("""
            SELECT resets_at FROM readings WHERE provider = ? AND window_minutes = ? AND scope = ? AND grp = ? AND resets_at BETWEEN ? AND ?
            ORDER BY ABS(resets_at - ?) LIMIT 1
            """, binds: [provider, Double(window), scope, group, Double(resets - Self.sameWindowWithin),
                         Double(resets + Self.sameWindowWithin), Double(resets)]) { sqlite3_column_int64($0, 0) }.first
    }

    private var message: String { db.map { String(cString: sqlite3_errmsg($0)) } ?? "no database" }

    // MARK: Writing

    /// Messages whose key is already there are ignored. Returns how many were new.
    @discardableResult
    public func insert(_ messages: [Message]) -> Int {
        lock.lock()
        defer { lock.unlock() }
        guard !messages.isEmpty else { return 0 }
        var added = 0
        transaction {
            guard let statement = prepare("""
                INSERT OR IGNORE INTO messages(provider, key, at, model, input, output, cache_read, cache_write)
                VALUES(?,?,?,?,?,?,?,?)
                """) else { return }
            defer { sqlite3_finalize(statement) }
            for item in messages {
                sqlite3_reset(statement)
                bind(statement, 1, item.provider.rawValue)
                bind(statement, 2, item.key)
                sqlite3_bind_double(statement, 3, item.at.timeIntervalSince1970)
                bind(statement, 4, item.model)
                sqlite3_bind_int64(statement, 5, Int64(item.tokens.input))
                sqlite3_bind_int64(statement, 6, Int64(item.tokens.output))
                sqlite3_bind_int64(statement, 7, Int64(item.tokens.cacheRead))
                sqlite3_bind_int64(statement, 8, Int64(item.tokens.cacheWrite))
                if sqlite3_step(statement) == SQLITE_DONE { added += Int(sqlite3_changes(db)) }
            }
        }
        return added
    }

    /// A reading of a window already there keeps the highest percentage, the first time it was seen and the last. A reset time
    /// within two minutes of a window that is there is that window: two readings of one window can differ by a second or two.
    ///
    /// A window can reset early (ADR 0019): a reading seen after the last one of the window's latest part, and at least
    /// `earlyResetDrop` points under its highest, starts a new part from the time it was seen. Any other reading goes to the part
    /// that was open when it was seen, and to the latest when it has no time: a file read again creates no part.
    ///
    /// A part is a reset once it has lasted `earlyResetConfirmedAfter` (ADR 0020): before that, a reading back within
    /// `earlyResetDrop` points of the part before joins the two again.
    public func upsert(_ readings: [Reading]) {
        lock.lock()
        defer { lock.unlock() }
        guard !readings.isEmpty else { return }
        transaction {
            guard let statement = prepare("""
                INSERT INTO readings(provider, window_minutes, scope, grp, resets_at, started_at, used_percent, first_observed,
                                     last_observed, source)
                VALUES(?,?,?,?,?,?,?,?,?,?)
                ON CONFLICT(provider, window_minutes, scope, grp, resets_at, started_at) DO UPDATE SET
                  used_percent = MAX(used_percent, excluded.used_percent),
                  first_observed = CASE WHEN excluded.first_observed IS NULL THEN first_observed
                                        WHEN first_observed IS NULL THEN excluded.first_observed
                                        ELSE MIN(first_observed, excluded.first_observed) END,
                  last_observed = CASE WHEN excluded.last_observed IS NULL THEN last_observed
                                       WHEN last_observed IS NULL THEN excluded.last_observed
                                       ELSE MAX(last_observed, excluded.last_observed) END
                """) else { return }
            defer { sqlite3_finalize(statement) }
            for item in readings {
                let scope = item.scope ?? ""
                let group = item.group ?? ""
                let rounded = Self.minute(item.resetsAt)
                let resets = existingReset(item.provider.rawValue, item.windowMinutes, scope, group, near: rounded) ?? rounded
                var known = parts(item.provider.rawValue, item.windowMinutes, scope, group, resets)
                if let joined = joined(known, by: item) {
                    let dropped = known[known.count - 1]
                    run("""
                        DELETE FROM readings
                        WHERE provider = ? AND window_minutes = ? AND scope = ? AND grp = ? AND resets_at = ? AND started_at = ?
                        """, [item.provider.rawValue, Int64(item.windowMinutes), scope, group, resets, dropped.started])
                    run("""
                        UPDATE readings SET used_percent = ?, last_observed = ?
                        WHERE provider = ? AND window_minutes = ? AND scope = ? AND grp = ? AND resets_at = ? AND started_at = ?
                        """, [joined.used, joined.last, item.provider.rawValue, Int64(item.windowMinutes), scope, group, resets,
                              joined.started])
                    known = known.dropLast(2) + [joined]
                }
                let started = part(for: item, of: known)
                sqlite3_reset(statement)
                bind(statement, 1, item.provider.rawValue)
                sqlite3_bind_int64(statement, 2, Int64(item.windowMinutes))
                bind(statement, 3, scope)
                bind(statement, 4, group)
                sqlite3_bind_int64(statement, 5, resets)
                sqlite3_bind_int64(statement, 6, started)
                sqlite3_bind_double(statement, 7, item.usedPercent)
                bind(statement, 8, item.firstObserved)
                bind(statement, 9, item.lastObserved)
                bind(statement, 10, item.source)
                sqlite3_step(statement)
            }
        }
    }

    /// One part of a window as stored: when it began (0 for the first), its highest percentage and when it was last seen.
    struct Part: Equatable {
        let started: Int64
        let used: Double
        let last: Double?
    }

    /// The parts of one window, the first first.
    private func parts(_ provider: String, _ window: Int, _ scope: String, _ group: String, _ resets: Int64) -> [Part] {
        rows("""
            SELECT started_at, used_percent, last_observed FROM readings
            WHERE provider = ? AND window_minutes = ? AND scope = ? AND grp = ? AND resets_at = ? ORDER BY started_at
            """, binds: [provider, Double(window), scope, group, Double(resets)]) {
            Part(started: sqlite3_column_int64($0, 0), used: sqlite3_column_double($0, 1),
                 last: sqlite3_column_type($0, 2) == SQLITE_NULL ? nil : sqlite3_column_double($0, 2))
        }
    }

    /// The start of the part a reading belongs to: a new one at an early reset, else the part open when it was seen.
    func part(for reading: Reading, of parts: [Part]) -> Int64 {
        guard let latest = parts.last else { return 0 }
        guard let seen = (reading.firstObserved ?? reading.lastObserved)?.timeIntervalSince1970 else { return latest.started }
        if let last = latest.last, seen > last, reading.usedPercent <= latest.used - Self.earlyResetDrop {
            return max(Self.minute(Date(timeIntervalSince1970: seen)), latest.started + 60)
        }
        return parts.last { Double($0.started) <= seen }?.started ?? parts[0].started
    }

    /// The latest two parts as one, when `reading` shows the latest was not a reset: seen within `earlyResetConfirmedAfter` of
    /// its start, and back within `earlyResetDrop` points of the part before (ADR 0020).
    func joined(_ parts: [Part], by reading: Reading) -> Part? {
        guard parts.count >= 2, let seen = (reading.firstObserved ?? reading.lastObserved)?.timeIntervalSince1970 else { return nil }
        let latest = parts[parts.count - 1], before = parts[parts.count - 2]
        guard seen >= Double(latest.started) - 60, seen - Double(latest.started) <= Self.earlyResetConfirmedAfter,
              reading.usedPercent > before.used - Self.earlyResetDrop else { return nil }
        return Part(started: before.started, used: max(before.used, latest.used),
                    last: [before.last, latest.last].compactMap { $0 }.max())
    }

    private static func minute(_ date: Date) -> Int64 { Int64((date.timeIntervalSince1970 / 60).rounded()) * 60 }

    // MARK: Reading

    public func messageCount(provider: Provider? = nil) -> Int {
        lock.lock()
        defer { lock.unlock() }
        return rows("SELECT COUNT(*) FROM messages" + (provider == nil ? "" : " WHERE provider = ?"),
                    binds: provider.map { [$0.rawValue] } ?? []) { Int(sqlite3_column_int64($0, 0)) }.first ?? 0
    }

    /// Input and output tokens for each model, and how many messages, from `since` on.
    public func modelTotals(provider: Provider, since: Date? = nil) -> [ModelTotal] {
        lock.lock()
        defer { lock.unlock() }
        return rows("""
            SELECT model, SUM(input), SUM(output), COUNT(*), SUM(cache_read), SUM(cache_write) FROM messages
            WHERE provider = ? AND at >= ? GROUP BY model
            """, binds: [provider.rawValue, since?.timeIntervalSince1970 ?? -1e18]) {
            ModelTotal(model: sqlite3_column_type($0, 0) == SQLITE_NULL ? nil : String(cString: sqlite3_column_text($0, 0)),
                       input: Int(sqlite3_column_int64($0, 1)), output: Int(sqlite3_column_int64($0, 2)),
                       messages: Int(sqlite3_column_int64($0, 3)), cacheRead: Int(sqlite3_column_int64($0, 4)),
                       cacheWrite: Int(sqlite3_column_int64($0, 5)))
        }
    }

    /// The totals of `modelTotals`, split by the size of the prompt of each message, for the cost (ADR 0016): a provider charges
    /// a long prompt more, and the split must be made message by message, before anything is added up.
    public func costTotals(provider: Provider, since: Date? = nil) -> [ModelTotal] {
        lock.lock()
        defer { lock.unlock() }
        return rows("""
            SELECT model, SUM(input), SUM(output), COUNT(*), SUM(cache_read), SUM(cache_write),
                   CASE WHEN input + cache_read + cache_write > 272000 THEN 272000
                        WHEN input + cache_read + cache_write > 100000 THEN 100000 ELSE 0 END AS prompt_over
            FROM messages WHERE provider = ? AND at >= ? GROUP BY model, prompt_over
            """, binds: [provider.rawValue, since?.timeIntervalSince1970 ?? -1e18]) {
            ModelTotal(model: sqlite3_column_type($0, 0) == SQLITE_NULL ? nil : String(cString: sqlite3_column_text($0, 0)),
                       input: Int(sqlite3_column_int64($0, 1)), output: Int(sqlite3_column_int64($0, 2)),
                       messages: Int(sqlite3_column_int64($0, 3)), cacheRead: Int(sqlite3_column_int64($0, 4)),
                       cacheWrite: Int(sqlite3_column_int64($0, 5)), promptOver: Int(sqlite3_column_int64($0, 6)))
        }
    }

    /// The readings of a provider whose window resets from `since` on, oldest first.
    public func readings(provider: Provider, since: Date? = nil) -> [Reading] {
        lock.lock()
        defer { lock.unlock() }
        return rows("""
            SELECT window_minutes, scope, resets_at, used_percent, first_observed, last_observed, source, started_at, grp FROM readings
            WHERE provider = ? AND resets_at >= ? ORDER BY resets_at, grp, started_at
            """, binds: [provider.rawValue, since?.timeIntervalSince1970 ?? -1e18]) { statement in
            Reading(provider: provider, windowMinutes: Int(sqlite3_column_int64(statement, 0)),
                    scope: sqlite3_column_text(statement, 1).map(String.init(cString:)).flatMap { $0.isEmpty ? nil : $0 },
                    group: sqlite3_column_text(statement, 8).map(String.init(cString:)).flatMap { $0.isEmpty ? nil : $0 },
                    resetsAt: Date(timeIntervalSince1970: TimeInterval(sqlite3_column_int64(statement, 2))),
                    usedPercent: sqlite3_column_double(statement, 3),
                    firstObserved: Self.date(statement, 4), lastObserved: Self.date(statement, 5),
                    source: String(cString: sqlite3_column_text(statement, 6)),
                    startedAt: sqlite3_column_int64(statement, 7) == 0 ? nil
                        : Date(timeIntervalSince1970: TimeInterval(sqlite3_column_int64(statement, 7))))
        }
    }

    /// The oldest message and reading kept, for "since when".
    public func oldest(provider: Provider) -> Date? {
        lock.lock()
        defer { lock.unlock() }
        let seconds = rows("SELECT MIN(at) FROM messages WHERE provider = ?", binds: [provider.rawValue]) {
            sqlite3_column_type($0, 0) == SQLITE_NULL ? nil : sqlite3_column_double($0, 0)
        }.first ?? nil
        return seconds.map { Date(timeIntervalSince1970: $0) }
    }

    /// The first moment a quota reading of the provider was seen, nil when there is none. The quota is kept only from the day the
    /// store began or the app first saw it, which is later than the tokens, whose logs go back further.
    public func oldestReading(provider: Provider) -> Date? {
        lock.lock()
        defer { lock.unlock() }
        let seconds = rows("SELECT MIN(COALESCE(first_observed, resets_at)) FROM readings WHERE provider = ?",
                           binds: [provider.rawValue]) {
            sqlite3_column_type($0, 0) == SQLITE_NULL ? nil : sqlite3_column_double($0, 0)
        }.first ?? nil
        return seconds.map { Date(timeIntervalSince1970: $0) }
    }

    private static func date(_ statement: OpaquePointer, _ column: Int32) -> Date? {
        sqlite3_column_type(statement, column) == SQLITE_NULL ? nil : Date(timeIntervalSince1970: sqlite3_column_double(statement, column))
    }

    // MARK: SQLite helpers

    private func exec(_ sql: String) throws {
        var error: UnsafeMutablePointer<CChar>?
        let result = sqlite3_exec(db, sql, nil, nil, &error)
        guard result == SQLITE_OK else {
            let text = error.map { String(cString: $0) } ?? message
            sqlite3_free(error)
            throw Failure(description: text, code: result)
        }
    }

    private func scalarInt(_ sql: String) throws -> Int {
        var statement: OpaquePointer?
        let prepared = sqlite3_prepare_v2(db, sql, -1, &statement, nil)
        guard prepared == SQLITE_OK, let statement else { throw Failure(description: "prepare: \(message)", code: prepared) }
        defer { sqlite3_finalize(statement) }
        let stepped = sqlite3_step(statement)
        guard stepped == SQLITE_ROW else { throw Failure(description: "step: \(message)", code: stepped) }
        return Int(sqlite3_column_int64(statement, 0))
    }

    private func prepare(_ sql: String) -> OpaquePointer? {
        var statement: OpaquePointer?
        return sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK ? statement : nil
    }

    private func transaction(_ body: () -> Void) {
        sqlite3_exec(db, "BEGIN IMMEDIATE", nil, nil, nil)
        body()
        sqlite3_exec(db, "COMMIT", nil, nil, nil)
    }

    private func bind(_ statement: OpaquePointer, _ index: Int32, _ value: String?) {
        if let value { sqlite3_bind_text(statement, index, value, -1, Self.transient) } else { sqlite3_bind_null(statement, index) }
    }

    private func bind(_ statement: OpaquePointer, _ index: Int32, _ value: Date?) {
        if let value { sqlite3_bind_double(statement, index, value.timeIntervalSince1970) } else { sqlite3_bind_null(statement, index) }
    }

    private func rows<T>(_ sql: String, binds: [Any] = [], _ map: (OpaquePointer) -> T) -> [T] {
        guard let statement = prepare(sql) else { return [] }
        defer { sqlite3_finalize(statement) }
        for (offset, value) in binds.enumerated() {
            let index = Int32(offset + 1)
            switch value {
            case let text as String: sqlite3_bind_text(statement, index, text, -1, Self.transient)
            case let number as Double: sqlite3_bind_double(statement, index, number)
            default: sqlite3_bind_null(statement, index)
            }
        }
        var result: [T] = []
        while sqlite3_step(statement) == SQLITE_ROW { result.append(map(statement)) }
        return result
    }
}
