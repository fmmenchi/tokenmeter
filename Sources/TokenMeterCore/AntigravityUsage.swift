import Foundation

/// The quota of a Google Antigravity login, read from its command line (ADR 0022): `agy usage --json` prints, for each
/// group of models, its windows with what is left and when they reset. The CLI asks Google's backend as the signed-in
/// account; tokenmeter reads no credential and keeps nothing of the answer but the quotas. There is no file between two
/// runs, so the reading lives in memory beside the collector (ADR 0021) and is written to the store as history.
public enum AntigravityUsage {
    public static let executableName = "agy"
    static let usageArguments = ["usage", "--json"]
    static let loginArguments = ["login", "--status"]
    static let versionArguments = ["--version"]
    /// What the card says while the CLI is not there, or nobody is signed in: the seed entry's hint.
    public static let installHint = "install the Antigravity CLI (agy) and sign in"
    /// The command is not available to a login with a Gemini API key (Google's pages, 2026-12-17; the text is not seen).
    public static let apiKeyHint = "not available with a Gemini API key login"

    /// Where the CLI usually is: the same places as `claude` (ADR 0015), and `PATH`.
    public static func locate(home: URL = FileManager.default.homeDirectoryForCurrentUser,
                              path: String = ProcessInfo.processInfo.environment["PATH"] ?? "",
                              system: [String] = ["/opt/homebrew/bin", "/usr/local/bin"]) -> URL? {
        let fixed = [".local/bin", ".npm-global/bin", ".bun/bin"].map { home.appendingPathComponent($0) }
            + system.map { URL(fileURLWithPath: $0) }
        let onPath = path.split(separator: ":").map { URL(fileURLWithPath: String($0)) }
        return (fixed + onPath).map { $0.appendingPathComponent(executableName) }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    // MARK: The answer

    /// The length of a bucket's `window`, in minutes: `weekly` was seen; the five hours were not, so the words a tool is
    /// likely to use are read. Nil for a word the app does not know: the window is then drawn under its own name.
    static func minutes(of window: String) -> Int? {
        switch window.lowercased().replacingOccurrences(of: "-", with: "_") {
        case "weekly", "week", "7d", "seven_day": 10080
        case "five_hour", "fivehour", "5h", "session", "5_hour", "five_hours": 300
        default: nil
        }
    }

    /// The reading in the command's answer, observed at `now`: one quota for each bucket of each group, with the group's name,
    /// the bucket's length or its own name, its fraction turned into a used percentage and its reset time. Read tolerantly: a
    /// bucket without a fraction has no quota, a group without buckets is left out, a reset time that cannot be read is
    /// none. Nil when the answer is not the command's.
    public static func parse(_ data: Data, now: Date) -> ProviderReading? {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let command = root["command"] as? [String: Any], let payload = command["data"] as? [String: Any],
              let groups = payload["groups"] as? [[String: Any]] else { return nil }
        var quotas: [ReportedQuota] = []
        for group in groups {
            guard let name = group["name"] as? String, !name.isEmpty, let buckets = group["buckets"] as? [[String: Any]] else { continue }
            for bucket in buckets {
                guard let fraction = (bucket["remaining_fraction"] as? NSNumber)?.doubleValue, fraction.isFinite else { continue }
                let window = (bucket["window"] as? String).flatMap(minutes(of:))
                let title = bucket["name"] as? String
                guard window != nil || title != nil else { continue }
                let resets = (bucket["reset_time"] as? String).flatMap(LogDate.parse)
                quotas.append(ReportedQuota(usedPercent: min(max(1 - fraction, 0), 1) * 100, windowMinutes: window, resetsAt: resets,
                                            observedAt: now, group: name, windowName: window == nil ? title : nil))
            }
        }
        return ProviderReading(quotas: quotas, quotaUpdatedAt: now)
    }

    /// The email of `agy login --status`: "Signed in as x@y (Google OAuth)." Nil for anything else, an API key's line too.
    public static func email(in status: String) -> String? {
        let line = status.trimmingCharacters(in: .whitespacesAndNewlines)
        guard line.hasPrefix("Signed in as "), let email = line.dropFirst("Signed in as ".count).split(separator: " ").first,
              email.contains("@") else { return nil }
        return String(email)
    }

    // MARK: Running the command

    /// What a run of the CLI gave back: its exit status, or none when it was stopped, and what it printed.
    struct Run: Sendable {
        let status: Int32?
        let stdout: Data
        let stderr: Data
        var timedOut: Bool { status == nil }
        /// The first line that says something, from stderr first: what a failure is reported as.
        var firstLine: String {
            [stderr, stdout].map { String(decoding: $0, as: UTF8.self) }.flatMap { $0.split(whereSeparator: \.isNewline) }
                .map { $0.trimmingCharacters(in: .whitespaces) }.first { !$0.isEmpty } ?? ""
        }
    }

    /// Resumes a continuation once, whichever of the exit and the timeout comes first.
    private final class Once: @unchecked Sendable {
        private let lock = NSLock()
        private var continuation: CheckedContinuation<Int32?, Never>?

        init(_ continuation: CheckedContinuation<Int32?, Never>) { self.continuation = continuation }

        func finish(_ status: Int32?) {
            lock.lock()
            let pending = continuation
            continuation = nil
            lock.unlock()
            pending?.resume(returning: status)
        }
    }

    /// Runs `executable` with `arguments` and waits at most `timeout` seconds, holding no thread; its output is read as it
    /// comes, so a long answer never blocks it. A run that is stopped has no status.
    static func run(executable: URL, arguments: [String], timeout: TimeInterval) async -> Run {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        process.currentDirectoryURL = FileManager.default.temporaryDirectory
        process.standardInput = FileHandle.nullDevice
        let out = Pipe(), err = Pipe()
        process.standardOutput = out
        process.standardError = err
        let outRead = Task.detached(priority: .utility) { out.fileHandleForReading.readDataToEndOfFile() }
        let errRead = Task.detached(priority: .utility) { err.fileHandleForReading.readDataToEndOfFile() }
        let status: Int32? = await withCheckedContinuation { continuation in
            let once = Once(continuation)
            process.terminationHandler = { once.finish($0.terminationStatus) }
            do { try process.run() } catch {
                out.fileHandleForWriting.closeFile()
                err.fileHandleForWriting.closeFile()
                once.finish(127)
                return
            }
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeout) {
                guard process.isRunning else { return }
                once.finish(nil)
                process.terminate()
            }
        }
        return Run(status: status, stdout: await outRead.value, stderr: await errRead.value)
    }

    /// The quota, as a fill result: `updated` with the reading; `unavailable` when there is no `agy` or the login is an API
    /// key; `failed` with the command's first line, or with the time it was given, otherwise.
    public static func fill(executable: URL?, now: Date, timeout: TimeInterval = 45) async -> FillResult {
        guard let executable else { return FillResult(outcome: .unavailable(installHint)) }
        let run = await run(executable: executable, arguments: usageArguments, timeout: timeout)
        if run.timedOut { return FillResult(outcome: .failed("agy usage did not answer in \(Int(timeout)) s")) }
        guard run.status == 0 else {
            let line = run.firstLine
            if line.lowercased().contains("api key") { return FillResult(outcome: .unavailable(apiKeyHint)) }
            return FillResult(outcome: .failed(line.isEmpty ? "agy usage exited \(run.status ?? -1)" : line))
        }
        guard let reading = parse(run.stdout, now: now) else { return FillResult(outcome: .failed("agy usage did not answer as expected")) }
        return FillResult(outcome: .updated, reading: reading)
    }

    /// Who is signed in, from `agy login --status`; nil when the CLI is not there, says nothing of the kind, or is slow.
    public static func login(executable: URL?, timeout: TimeInterval = 15) async -> String? {
        guard let executable else { return nil }
        let run = await run(executable: executable, arguments: loginArguments, timeout: timeout)
        guard run.status == 0 else { return nil }
        return email(in: String(decoding: run.stdout, as: UTF8.self))
    }

    /// The CLI's version, the first line `agy --version` prints ("1.5.32" on 2026-12-17); nil when it is not there or is slow.
    public static func version(executable: URL?, timeout: TimeInterval = 15) async -> String? {
        guard let executable else { return nil }
        let run = await run(executable: executable, arguments: versionArguments, timeout: timeout)
        guard run.status == 0 else { return nil }
        let line = run.firstLine
        return line.isEmpty ? nil : line
    }
}

/// The fill of an Antigravity entry (ADR 0022): every ten minutes in the background, because a reading is old after ten
/// (ADR 0002), and when the person asks, never twice in a minute.
public struct AntigravityUsageFill: Fill {
    public let executable: URL?
    public let timeout: TimeInterval
    public let schedule = FillSchedule.provider(background: 600, atMostEvery: 60)

    public init(executable: URL? = AntigravityUsage.locate(), timeout: TimeInterval = 45) {
        self.executable = executable
        self.timeout = timeout
    }

    public func fill(_ request: FillRequest) async -> FillResult {
        await AntigravityUsage.fill(executable: executable, now: request.now, timeout: timeout)
    }
}
