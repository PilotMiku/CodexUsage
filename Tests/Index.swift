import Foundation

@main struct IndexTests {
    static func main() throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("usage-tests-" + UUID().uuidString)
        defer { try? fm.removeItem(at: tmp) }
        let live = tmp.appendingPathComponent("sessions/2026/12/31")
        let archive = tmp.appendingPathComponent("archived_sessions")
        let cache = tmp.appendingPathComponent("cache/index.json")
        let log = live.appendingPathComponent("rollout-main.jsonl")
        let fork = archive.appendingPathComponent("rollout-child.jsonl")
        func makeIndex(_ gmt: Int = 8) -> UsageIndex {
            UsageIndex(base: tmp, cacheURL: cache, home: "/Users/test", zone: TimeZone(secondsFromGMT: gmt*3600))
        }
        let index = makeIndex()
        precondition(index.scan().noFolder)
        try fm.createDirectory(at: live, withIntermediateDirectories: true)
        try fm.createDirectory(at: archive, withIntermediateDirectories: true)
        let before = "2026-12-30T15:59:59.123Z", after = "2026-12-30T16:00:01Z"
        func event(_ type: String, _ payload: JSONObject, _ timestamp: String = "2026-12-30T15:59:59.123Z") throws -> String {
            let p = try JSONSerialization.data(withJSONObject: payload)
            return "{\"timestamp\":\"" + timestamp + "\",\"type\":\"" + type + "\",\"payload\":" + String(decoding: p,as:UTF8.self) + "}\n"
        }
        func meta(_ id: String, _ dir: String, _ parent: Bool=false) throws -> String {
            var p: JSONObject = ["id":id,"cwd":dir]
            if parent {
                p["forked_from_id"] = "root"
                p["source"] = ["subagent":["thread_spawn":["depth":1]]]
            }
            return try event("session_meta",p)
        }
        func tokens(_ v: Int) -> [String:Int] {
            ["input_tokens":v*10,"cached_input_tokens":v*7,"output_tokens":v*3,"reasoning_output_tokens":v,"total_tokens":v*13]
        }
        func usage(_ sum:Int,_ last:Int,_ timestamp:String) throws -> String {
            let info = ["total_token_usage": tokens(sum), "last_token_usage":tokens(last)]
            // Keep the type at the beginning, like real rollouts.
            let t = String(decoding: try JSONSerialization.data(withJSONObject:info),as:UTF8.self)
            return "{\"timestamp\":\"" + timestamp + "\",\"type\":\"event_msg\",\"payload\":{\"type\":\"token_count\",\"info\":" + t + "}}\n"
        }
        func append(_ content: String) throws {
            let file = try FileHandle(forWritingTo: log)
            try file.seekToEnd()
            try file.write(contentsOf: Data(content.utf8))
            try file.close()
        }
        let a = try meta("root","/Users/test/alpha") + event("turn_context",["model":"a"])
        let message = try event("response_item",["body":"sensitive-content-" + String(repeating:"x",count:1_100_000)])
        let b = try usage(10,10,before)
        let c = try usage(12,2,after)
        let start = try a + message + b + b + event("turn_context",["model":"b"])
        try Data((start + c.prefix(98)).utf8).write(to:log)
        let first = index.scan()
        precondition(first.sessions.count == 1 && first.malformed == 0)
        precondition(first.sessions[0].rows.count == 1 && first.sessions[0].rows[0].tokens.total == 130)
        precondition(first.sessions[0].rows[0].day == "2026-12-30")
        precondition(first.sessions[0].project == "~/alpha" && first.sessions[0].rows[0].model == "a")
        try append(String(c.dropFirst(98).dropLast()))
        let second = index.scan()
        let row = second.sessions[0].rows[1]
        precondition(row.day == "2026-12-31" && row.tokens.total == 26 && row.tokens.cached == 14 && row.model == "b")
        try append("\n" + c)
        let child = try meta("child","/Users/test/beta",true) + a + usage(13,1,after) + usage(15,2,after)
        try Data(child.utf8).write(to:fork)
        try fm.copyItem(at:log,to:archive.appendingPathComponent("copy.jsonl"))
        let resume = makeIndex()
        let third = resume.scan()
        precondition(third.sessions.count == 2 && third.excluded == 156 && third.forks == 1)
        let agent = third.sessions.first { $0.kind == "agent" }!
        precondition(agent.project == "~/beta" && agent.rows[0].tokens.total == 39)
        let cacheText = try String(contentsOf:cache,encoding:.utf8)
        precondition(!cacheText.contains("sensitive-content"))
        let utc = makeIndex(0).scan()
        precondition(utc.sessions.allSatisfy { $0.rows.allSatisfy { $0.day == "2026-12-30" } })
        try fm.removeItem(at:archive)
        let replacement = try meta("new","/Users/test") + event("turn_context",["model":"codex-auto-review"]) + usage(5,5,before)
        try Data(replacement.utf8).write(to:log,options:.atomic)
        let changed = resume.scan()
        precondition(changed.sessions.count == 1 && changed.sessions[0].kind == "review")
        precondition(changed.sessions[0].rows[0].tokens.total == 65 && changed.sessions[0].project == "~")
        print("Index tests passed · timezone, segmented reads, partial append, duplicate, fork, cache, replacement, archive and privacy")
    }
}
