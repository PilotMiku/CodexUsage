import Foundation
import Darwin

typealias JSONObject = [String: Any]

struct Tokens: Codable, Equatable {
    var input = 0
    var cached = 0
    var output = 0
    var reasoning = 0
    var total: Int { input + output }

    init() {}
    init?(_ object: Any?) {
        guard let data = object as? JSONObject,
              let input = data["input_tokens"] as? Int,
              let output = data["output_tokens"] as? Int, input >= 0, output >= 0 else { return nil }
        self.input = input
        self.output = output
        cached = min(input, max(0, data["cached_input_tokens"] as? Int ?? 0))
        reasoning = min(output, max(0, data["reasoning_output_tokens"] as? Int ?? 0))
    }
    func delta(from old: Tokens) -> Tokens {
        var d = Tokens()
        d.input = max(0, input - old.input)
        d.output = max(0, output - old.output)
        d.cached = min(d.input, max(0, cached - old.cached))
        d.reasoning = min(d.output, max(0, reasoning - old.reasoning))
        return d
    }
    mutating func add(_ d: Tokens) {
        input += d.input
        cached += d.cached
        output += d.output
        reasoning += d.reasoning
    }
}

struct Segment: Codable {
    var day: String
    var model: String
    var tokens: Tokens
}
struct Session: Codable {
    var project = "未标记目录"
    var kind = "main"
    var rows: [Segment] = []
}
struct Snapshot: Codable {
    var today: String
    var updated: String
    var zone: String
    var sessions: [Session] = []
    var skipped = 0
    var malformed = 0
    var excluded = 0
    var forks = 0
    var noFolder = false
    var cacheError = false
}

final class Clock {
    let zone: TimeZone
    private let standard = ISO8601DateFormatter()
    private let fraction = ISO8601DateFormatter()
    private let date = DateFormatter()
    private let time = DateFormatter()

    init(zone: TimeZone) {
        self.zone = zone
        fraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        for f in [date, time] {
            f.locale = Locale(identifier: "en_US_POSIX")
            f.calendar = Calendar(identifier: .gregorian)
            f.timeZone = zone
        }
        date.dateFormat = "yyyy-MM-dd"
        time.dateFormat = "HH:mm:ss"
    }
    func day(_ stamp: String) -> String? {
        guard let parsed = (stamp.contains(".") ? fraction : standard).date(from: stamp) else { return nil }
        return date.string(from: parsed)
    }
    func snapshot() -> Snapshot {
        let now = Date()
        return Snapshot(today: date.string(from: now), updated: time.string(from: now), zone: zone.identifier)
    }
}

// Only the first session_meta belongs to this rollout. A subagent may replay
// the parent's metadata, including its ID, later in the same file.
struct LogState: Codable {
    var id = ""
    var model = "未知模型"
    var session = Session()
    var forked = false
    var excluded = 0
    var last = Tokens()
    var malformed = 0
    var inode: UInt64 = 0
    var size: UInt64 = 0
    var offset: UInt64 = 0
    var modified: Double = 0

    mutating func process(_ bytes: UnsafeRawBufferPointer, clock: Clock, home: String, final: Bool) -> Bool {
        guard !bytes.isEmpty else { return true }
        // Skip message and tool output records without decoding their bodies.
        let head = String(decoding: bytes.prefix(160), as: UTF8.self)
        let relevant = head.contains("\"session_meta\"") || head.contains("\"turn_context\"") ||
            head.contains("\"token_count\"")
        if !relevant { return !final || bytes.last == 125 }
        guard let line = try? JSONSerialization.jsonObject(with: Data(bytes)) as? JSONObject,
              let type = line["type"] as? String, let payload = line["payload"] as? JSONObject else {
            if !final { malformed += 1 }
            return !final
        }
        switch type {
        case "session_meta" where id.isEmpty:
            id = (payload["id"] ?? payload["session_id"]) as? String ?? ""
            forked = payload["forked_from_id"] as? String != nil
            if let cwd = payload["cwd"] as? String, !cwd.isEmpty {
                let dir = (cwd as NSString).standardizingPath
                session.project = dir == home ? "~" : (dir.hasPrefix(home + "/") ? "~" + dir.dropFirst(home.count) : dir)
            }
            if let agent = (payload["source"] as? JSONObject)?["subagent"] as? JSONObject {
                session.kind = (agent["other"] as? String)?.hasPrefix("guardian") == true ? "review" : "agent"
            }
            if let initial = payload["model"] as? String { model = initial }
        case "turn_context":
            if let m = payload["model"] as? String, !m.isEmpty { model = m }
        case "event_msg" where payload["type"] as? String == "token_count":
            guard let info = payload["info"] as? JSONObject else { return true }
            guard let sum = Tokens(info["total_token_usage"]), let stamp = line["timestamp"] as? String,
                  let day = clock.day(stamp) else { malformed += 1; return true }
            if sum == last { return true }
            let latest = Tokens(info["last_token_usage"])
            var d = sum.delta(from: last)
            if forked && last.total == 0, let latest, sum.total > latest.total {
                // The first cumulative counter includes the parent's history.
                excluded += sum.total - latest.total
                d = latest
            } else if sum.total < last.total {
                d = latest ?? sum
            }
            last = sum
            guard d.total > 0 else { return true }
            if model == "codex-auto-review" { session.kind = "review" }
            if let i = session.rows.indices.last, session.rows[i].day == day, session.rows[i].model == model {
                session.rows[i].tokens.add(d)
            } else {
                session.rows.append(Segment(day: day, model: model, tokens: d))
            }
        default: break
        }
        return true
    }

    mutating func read(_ url: URL, length: UInt64, clock: Clock, home: String) throws {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        try file.seek(toOffset: offset)
        var remaining = length - offset
        var pending = Data()
        while remaining > 0 {
            let limit = Int(min(remaining, 1024 * 1024))
            guard let block = try file.read(upToCount: limit), !block.isEmpty else {
                throw CocoaError(.fileReadUnknown)
            }
            remaining -= UInt64(block.count)
            pending.append(block)
            let consumed = pending.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> Int in
                guard let base = raw.baseAddress else { return 0 }
                var start = 0
                while start < raw.count, let nl = memchr(base + start, 10, raw.count - start) {
                    let end = base.distance(to: UnsafeRawPointer(nl))
                    let line = UnsafeRawBufferPointer(rebasing: raw[start..<end])
                    _ = process(line, clock: clock, home: home, final: false)
                    start = end + 1
                }
                if remaining == 0 && start < raw.count {
                    let tail = UnsafeRawBufferPointer(rebasing: raw[start...])
                    if process(tail, clock: clock, home: home, final: true) { return raw.count }
                }
                return start
            }
            offset += UInt64(consumed)
            pending = Data(pending.dropFirst(consumed))
        }
    }
}

private struct Cache: Codable {
    var zone: String
    var files: [String: LogState] = [:]
}

final class UsageIndex {
    private let fm = FileManager.default
    private let base: URL
    private let cacheURL: URL?
    private let home: String
    private let fixedZone: TimeZone?
    private var cache: Cache
    private var needsSave = false

    init(base: URL, cacheURL: URL?, home: String = NSHomeDirectory(), zone: TimeZone? = nil) {
        self.base = base
        self.cacheURL = cacheURL
        self.home = home
        self.fixedZone = zone
        self.cache = Cache(zone: "")
        if let cacheURL, let data = try? Data(contentsOf: cacheURL),
           let stored = try? JSONDecoder().decode(Cache.self, from: data) {
            self.cache = stored
        }
    }
    static func local() -> UsageIndex {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let path = ProcessInfo.processInfo.environment["CODEX_HOME"].map { URL(fileURLWithPath: $0) }
        return UsageIndex(base: path ?? home.appendingPathComponent(".codex"),
                          cacheURL: home.appendingPathComponent("Library/Caches/local.codex.usage/index-v1.json"))
    }

    func scan() -> Snapshot {
        let zone = fixedZone ?? TimeZone.autoupdatingCurrent
        let clock = Clock(zone: zone)
        var result = clock.snapshot()
        if cache.zone != zone.identifier {
            cache = Cache(zone: zone.identifier)
            needsSave = true
        }
        var present = Set<String>()
        var sessions = [String: LogState]()
        var found = false
        for dir in ["sessions", "archived_sessions"] {
            let root = base.appendingPathComponent(dir)
            guard fm.fileExists(atPath: root.path) else { continue }
            found = true
            guard let entries = fm.enumerator(at: root, includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles, .skipsPackageDescendants], errorHandler: { _, _ in
                    result.skipped += 1
                    return true
                }) else { result.skipped += 1; continue }
            for case let url as URL in entries where url.pathExtension == "jsonl" {
                let key = url.path
                present.insert(key)
                let previous = cache.files[key]
                do {
                    let attr = try fm.attributesOfItem(atPath: key)
                    guard attr[.type] as? FileAttributeType == .typeRegular,
                          let size = (attr[.size] as? NSNumber)?.uint64Value,
                          let inode = (attr[.systemFileNumber] as? NSNumber)?.uint64Value,
                          let modified = (attr[.modificationDate] as? Date)?.timeIntervalSince1970 else { continue }
                    if previous?.size != size || previous?.inode != inode || previous?.modified != modified {
                        var state = LogState()
                        if let old = previous, old.inode == inode, old.size < size, old.offset <= old.size {
                            state = old
                        }
                        try state.read(url, length: size, clock: clock, home: home)
                        state.size = size
                        state.modified = modified
                        state.inode = inode
                        cache.files[key] = state
                        needsSave = true
                    }
                } catch { result.skipped += 1 }
                if let state = cache.files[key] {
                    let identifier = state.id.isEmpty ? key : state.id
                    if (sessions[identifier]?.modified ?? -1) < state.modified {
                        sessions[identifier] = state
                    }
                }
            }
        }
        result.noFolder = !found
        if result.skipped == 0 && found && present.count < cache.files.count {
            cache.files = cache.files.filter { present.contains($0.key) }
            needsSave = true
        }
        for id in sessions.keys.sorted() {
            guard let state = sessions[id] else { continue }
            result.malformed += state.malformed
            if state.excluded > 0 { result.excluded += state.excluded; result.forks += 1 }
            if !state.session.rows.isEmpty { result.sessions.append(state.session) }
        }
        if let cacheURL, needsSave && found {
            do {
                try fm.createDirectory(at: cacheURL.deletingLastPathComponent(), withIntermediateDirectories: true,
                                       attributes: [.posixPermissions: 0o700])
                try JSONEncoder().encode(cache).write(to: cacheURL, options: .atomic)
                try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: cacheURL.path)
                needsSave = false
            } catch { result.cacheError = true }
        }
        return result
    }
}
