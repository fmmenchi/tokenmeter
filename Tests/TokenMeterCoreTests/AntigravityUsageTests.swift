import XCTest
@testable import TokenMeterCore

/// ADR 0022: the Antigravity CLI's answer, parsed, and the command found and run.
final class AntigravityUsageTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_797_600_000)

    /// The shape `agy usage --json` printed on 2026-12-17 with version 1.5.32, the figures changed.
    static let answer = """
    {"conversation_id":"c0ffee","status":"SUCCESS","response":"Gemini Models\\n  Weekly Limit Remaining: 63%",
     "duration_seconds":1,"num_turns":1,
     "usage":{"input_tokens":0,"output_tokens":0,"thinking_tokens":0,"cache_read_tokens":0,"total_tokens":0},
     "command":{"name":"usage","data":{
       "description":"Within each group, models share a weekly limit. Quota is consumed proportionally to the cost of the tokens.",
       "groups":[{"name":"Gemini Models","description":"Models within this group: Gemini 4 Hydrogen",
         "buckets":[{"id":"gemini-weekly","name":"Weekly Limit Remaining",
           "description":"You have used some of your weekly limit, it will fully refresh in 6 days, 12 hours.",
           "window":"weekly","remaining_fraction":0.63,"reset_time":"2026-12-23T21:00:00Z"}]}]}}}
    """

    private func tempDir() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    private func script(_ body: String, in dir: URL, named name: String = "agy") throws -> URL {
        let url = dir.appendingPathComponent(name)
        try Data("#!/bin/sh\n\(body)\n".utf8).write(to: url)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        return url
    }

    func testTheAnswerOfTheCommandIsOneQuotaPerBucketWithItsGroup() throws {
        let reading = try XCTUnwrap(AntigravityUsage.parse(Data(Self.answer.utf8), now: now))
        XCTAssertEqual(reading.quotas.count, 1)
        let weekly = reading.quotas[0]
        XCTAssertEqual(weekly.group, "Gemini Models")
        XCTAssertEqual(weekly.windowMinutes, 10080)
        XCTAssertNil(weekly.windowName, "a known length needs no name")
        XCTAssertEqual(weekly.usedPercent, 37, accuracy: 1e-9)
        XCTAssertEqual(weekly.resetsAt, LogDate.parse("2026-12-23T21:00:00Z"))
        XCTAssertEqual(weekly.observedAt, now)
        XCTAssertEqual(reading.quotaUpdatedAt, now)
        XCTAssertNil(weekly.scope)
        XCTAssertEqual(reading.events, [], "no tokens are counted")
        XCTAssertNil(reading.plan)
    }

    func testTheWordsOfAWindow() {
        for word in ["weekly", "Weekly", "week", "7d"] { XCTAssertEqual(AntigravityUsage.minutes(of: word), 10080, word) }
        for word in ["five_hour", "five-hour", "5h", "session", "FiveHour"] { XCTAssertEqual(AntigravityUsage.minutes(of: word), 300, word) }
        XCTAssertNil(AntigravityUsage.minutes(of: "daily"), "a day is not a window the entry has: it keeps its name")
    }

    func testABucketOfAnUnknownWindowKeepsItsNameAndABadBucketIsLeftOut() throws {
        let json = """
        {"command":{"data":{"groups":[
          {"name":"Gemini Models","buckets":[
            {"id":"a","name":"Daily limit","window":"daily","remaining_fraction":0.25,"reset_time":"not a date"},
            {"id":"b","name":"No fraction","window":"weekly"},
            {"id":"c","window":"weekly","remaining_fraction":1.5,"reset_time":"2026-12-23T21:00:00Z"},
            {"id":"d","window":"mystery","remaining_fraction":0.5}]},
          {"name":"Empty","buckets":[]},
          {"description":"no name","buckets":[{"id":"e","window":"weekly","remaining_fraction":0.5}]}]}}}
        """
        let reading = try XCTUnwrap(AntigravityUsage.parse(Data(json.utf8), now: now))
        XCTAssertEqual(reading.quotas.map(\.windowName), ["Daily limit", nil], "d has neither a length nor a name: left out")
        XCTAssertEqual(reading.quotas.map(\.windowMinutes), [nil, 10080])
        XCTAssertNil(reading.quotas[0].resetsAt, "a reset time that cannot be read is none")
        XCTAssertEqual(reading.quotas[0].usedPercent, 75, accuracy: 1e-9)
        XCTAssertEqual(reading.quotas[1].usedPercent, 0, "a fraction over 1 is clamped, never a negative use")
    }

    func testAnAnswerThatIsNotTheCommandsIsNil() {
        XCTAssertNil(AntigravityUsage.parse(Data("not json".utf8), now: now))
        XCTAssertNil(AntigravityUsage.parse(Data(#"{"status":"SUCCESS"}"#.utf8), now: now))
        XCTAssertEqual(AntigravityUsage.parse(Data(#"{"command":{"data":{"groups":[]}}}"#.utf8), now: now)?.quotas, [],
                       "no group is a reading with no quota, not a failure")
    }

    func testTheLoginLineGivesTheEmailAndNothingElseDoes() {
        XCTAssertEqual(AntigravityUsage.email(in: "Signed in as mario.rossi@example.com (Google OAuth).\n"), "mario.rossi@example.com")
        XCTAssertNil(AntigravityUsage.email(in: "Not signed in."))
        XCTAssertNil(AntigravityUsage.email(in: "Signed in as (API key)."))
        XCTAssertNil(AntigravityUsage.email(in: ""))
    }

    func testTheCliIsFoundInTheUsualPlacesAndNotWhenItIsAbsent() throws {
        let home = try tempDir()
        XCTAssertNil(AntigravityUsage.locate(home: home, path: "", system: []))
        let local = home.appendingPathComponent(".local/bin")
        try FileManager.default.createDirectory(at: local, withIntermediateDirectories: true)
        let agy = try script("exit 0", in: local)
        XCTAssertEqual(AntigravityUsage.locate(home: home, path: "", system: []), agy)
        let onPath = try tempDir()
        let other = try script("exit 0", in: onPath)
        XCTAssertEqual(AntigravityUsage.locate(home: try tempDir(), path: onPath.path, system: []), other)
    }

    func testARunThatAnswersIsUpdatedWithTheReading() async throws {
        let dir = try tempDir()
        let file = dir.appendingPathComponent("answer.json")
        try Data(Self.answer.utf8).write(to: file)
        let agy = try script("[ \"$1 $2\" = 'usage --json' ] || exit 9; cat '\(file.path)'", in: dir)
        let result = await AntigravityUsage.fill(executable: agy, now: now)
        XCTAssertEqual(result.outcome, .updated)
        XCTAssertEqual(result.reading?.quotas.map(\.group), ["Gemini Models"])
    }

    func testNoExecutableIsUnavailableWithTheInstallHint() async {
        let result = await AntigravityUsage.fill(executable: nil, now: now)
        XCTAssertEqual(result.outcome, .unavailable(AntigravityUsage.installHint))
        XCTAssertNil(result.reading)
    }

    func testAnApiKeyLoginIsUnavailableAndAnotherFailureSaysItsFirstLine() async throws {
        let dir = try tempDir()
        let apiKey = try script("echo 'Error: usage is not available when signed in with an API key' >&2; exit 1", in: dir, named: "agy-key")
        let keyOutcome = await AntigravityUsage.fill(executable: apiKey, now: now).outcome
        XCTAssertEqual(keyOutcome, .unavailable(AntigravityUsage.apiKeyHint))
        let offline = try script("echo '' >&2; echo 'dial tcp: no such host' >&2; exit 1", in: dir, named: "agy-off")
        let offlineOutcome = await AntigravityUsage.fill(executable: offline, now: now).outcome
        XCTAssertEqual(offlineOutcome, .failed("dial tcp: no such host"))
        let silent = try script("exit 3", in: dir, named: "agy-silent")
        let silentOutcome = await AntigravityUsage.fill(executable: silent, now: now).outcome
        XCTAssertEqual(silentOutcome, .failed("agy usage exited 3"))
        let garbage = try script("echo 'hello'", in: dir, named: "agy-garbage")
        let garbageOutcome = await AntigravityUsage.fill(executable: garbage, now: now).outcome
        XCTAssertEqual(garbageOutcome, .failed("agy usage did not answer as expected"))
    }

    func testARunThatTakesTooLongIsStopped() async throws {
        let agy = try script("sleep 10", in: try tempDir())
        let started = Date()
        let result = await AntigravityUsage.fill(executable: agy, now: now, timeout: 0.3)
        XCTAssertEqual(result.outcome, .failed("agy usage did not answer in 0 s"))
        XCTAssertLessThan(Date().timeIntervalSince(started), 5)
    }

    func testALongAnswerDoesNotBlockTheRun() async throws {
        let dir = try tempDir()
        let agy = try script("yes 'x' | head -c 300000; echo", in: dir)
        let run = await AntigravityUsage.run(executable: agy, arguments: [], timeout: 10)
        XCTAssertEqual(run.status, 0)
        XCTAssertGreaterThan(run.stdout.count, 200_000)
    }

    func testTheLoginIsReadFromTheStatusCommand() async throws {
        let dir = try tempDir()
        let agy = try script("[ \"$1 $2\" = 'login --status' ] || exit 9; echo 'Signed in as mario.rossi@example.com (Google OAuth).'", in: dir)
        let email = await AntigravityUsage.login(executable: agy)
        XCTAssertEqual(email, "mario.rossi@example.com")
        let none = await AntigravityUsage.login(executable: nil)
        XCTAssertNil(none)
    }

    func testTheVersionIsTheFirstLineOfTheVersionCommand() async throws {
        let dir = try tempDir()
        let agy = try script("[ \"$1\" = '--version' ] || exit 9; echo '1.5.32'", in: dir)
        let version = await AntigravityUsage.version(executable: agy)
        XCTAssertEqual(version, "1.5.32")
        let silent = try script("exit 0", in: dir, named: "agy-silent")
        let none = await AntigravityUsage.version(executable: silent)
        XCTAssertNil(none)
    }

    func testTheFillDeclaresItsSchedule() {
        XCTAssertEqual(AntigravityUsageFill(executable: nil).schedule, .provider(background: 600, atMostEvery: 60))
    }
}
