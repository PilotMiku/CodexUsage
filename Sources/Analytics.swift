import Foundation

struct UsageQuery: Equatable {
    var period = "30"
    var source = "all"
    var project = ""
    var model = ""
    var day = ""
    var from = ""
    var to = ""
}

struct Bucket: Identifiable, Equatable {
    var key: String
    var id: String { key }
    private var tokens = Tokens()
    private var lastSession = -1
    private(set) var count = 0

    var input: Int { tokens.input }
    var cached: Int { tokens.cached }
    var output: Int { tokens.output }
    var reasoning: Int { tokens.reasoning }
    var total: Int { tokens.total }
    var fresh: Int { input - cached }
    var rate: Double { input == 0 ? 0 : Double(cached) / Double(input) * 100 }

    init(key: String = "") { self.key = key }

    fileprivate mutating func add(_ usage: Tokens, session: Int) {
        tokens.add(usage)
        // All rows in one session are processed consecutively, even across
        // changes of model or day. Count each session once per bucket.
        if lastSession != session {
            count += 1
            lastSession = session
        }
    }
}

struct Summary: Equatable {
    var from = ""
    var to = ""
    var total = Bucket()
    var days: [Bucket] = []
    var models: [Bucket] = []
    var projects: [Bucket] = []
    var active = 0
}

enum Analytics {
    private static func range(_ data: Snapshot, _ query: UsageQuery) -> (String, String) {
        let end = data.today
        switch query.period {
        case "custom": return (query.from, query.to)
        case "all":
            let earliest = data.sessions.lazy.flatMap(\.rows).map(\.day).min() ?? end
            return (min(earliest, end), end)
        case "month": return (String(end.prefix(8)) + "01", end)
        default:
            guard let last = try? calendarDay.parse(end) else { return (end, end) }
            let count = Int(query.period).flatMap { (1...36600).contains($0) ? $0 : nil } ?? 30
            let first = last.addingTimeInterval(Double(1 - count) * 86_400)
            return (calendarDay.format(first), end)
        }
    }

    // The scanner already converted event timestamps to the user's local day.
    // Enumerate these civil day labels in GMT to avoid skipping days at DST.
    private static let calendarDay = Date.ISO8601FormatStyle(timeZone: .gmt).year().month().day()

    private static func days(from: String, to: String) -> [String] {
        guard let first = try? calendarDay.parse(from), let last = try? calendarDay.parse(to), first <= last else {
            return []
        }
        let distance = Int(last.timeIntervalSince(first) / 86_400)
        return (0...distance).map { calendarDay.format(first.addingTimeInterval(Double($0) * 86_400)) }
    }

    private static func forEachMatch(_ data: Snapshot, _ q: UsageQuery, from: String, to: String,
                                     visit: (Int, Session, Segment) -> Void) {
        for (index, session) in data.sessions.enumerated() {
            if !q.project.isEmpty && q.project != session.project { continue }
            switch q.source {
            case "", "all": break
            case "noReview": if session.kind == "review" { continue }
            default: if session.kind != q.source { continue }
            }
            for segment in session.rows where segment.day >= from && segment.day <= to {
                if !q.model.isEmpty && q.model != segment.model { continue }
                visit(index, session, segment)
            }
        }
    }

    static func summarize(_ data: Snapshot, _ q: UsageQuery) -> Summary {
        let (start, end) = range(data, q)
        var result = Summary(from: start, to: end)
        let labels = days(from: start, to: end)
        var daily: [String: Bucket] = [:]
        var models: [String: Bucket] = [:]
        var projects: [String: Bucket] = [:]
        guard !labels.isEmpty else { return result }
        forEachMatch(data, q, from: start, to: end) { index, session, segment in
            daily[segment.day, default: Bucket(key: segment.day)].add(segment.tokens, session: index)
            // Selecting a point keeps the surrounding trend visible.
            if !q.day.isEmpty && q.day != segment.day { return }
            result.total.add(segment.tokens, session: index)
            models[segment.model, default: Bucket(key: segment.model)].add(segment.tokens, session: index)
            projects[session.project, default: Bucket(key: session.project)].add(segment.tokens, session: index)
        }
        func ranked(_ a: Bucket, _ b: Bucket) -> Bool {
            a.total == b.total ? a.key.localizedCompare(b.key) == .orderedAscending : a.total > b.total
        }
        result.days = labels.map { daily[$0] ?? Bucket(key: $0) }
        result.active = result.days.filter { $0.total > 0 && (q.day.isEmpty || $0.key == q.day) }.count
        result.models = models.values.sorted(by: ranked)
        result.projects = projects.values.sorted(by: ranked)
        return result
    }

    static func csv(_ data: Snapshot, _ q: UsageQuery) -> String {
        let (start, end) = range(data, q)
        var groups: [[String]: Bucket] = [:]
        forEachMatch(data, q, from: start, to: end) { index, session, segment in
            if !q.day.isEmpty && q.day != segment.day { return }
            let key = [segment.day, session.project, segment.model, session.kind]
            groups[key, default: Bucket()].add(segment.tokens, session: index)
        }
        let header = L10n.isEnglish
            ? ["Date", "Project directory", "Model", "Session type", "Total tokens", "Input tokens",
               "Cached input", "Uncached input", "Output tokens", "Reasoning tokens", "Unique sessions"]
            : ["日期", "项目目录", "模型", "会话类型", "Token 总量", "输入", "其中缓存输入",
                      "未缓存输入", "输出", "其中推理", "去重会话数"]
        let kinds = L10n.isEnglish
            ? ["main": "Main", "agent": "Subagent", "review": "Auto-review"]
            : ["main": "主会话", "agent": "子代理", "review": "自动审查"]
        func quote(_ text: String) -> String {
            let initial = text.first { !$0.isWhitespace && $0 != "\u{feff}" }
            let prefix = initial.map { "=+@-".contains($0) } == true ? "'" : ""
            return "\"" + prefix + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        var lines = [header.map(quote).joined(separator: ",")]
        let ordered = groups.keys.sorted { a, b in
            a.lexicographicallyPrecedes(b) { $0.localizedCompare($1) == .orderedAscending }
        }
        for fields in ordered {
            guard let bucket = groups[fields] else { continue }
            var row = [fields[0], L10n.displayName(fields[1]), L10n.displayName(fields[2]), kinds[fields[3]] ?? fields[3]]
            let values = [bucket.total, bucket.input, bucket.cached, bucket.fresh, bucket.output, bucket.reasoning, bucket.count]
            row.append(contentsOf: values.map(String.init))
            lines.append(row.map(quote).joined(separator: ","))
        }
        return lines.joined(separator: "\r\n")
    }
}
