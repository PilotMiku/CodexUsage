import Foundation

// swiftc -swift-version 5 -D CHECK Sources/{Usage,Localization,Analytics,Store}.swift Tests/StoreTests.swift -o .build/store-tests
// .build/store-tests
// Exercises the actual main-run-loop timer. No application or window is started.
@main
@MainActor
struct StoreTests {
    enum Failure: Error { case failed(String) }

    static func check(_ condition: Bool, _ message: String) throws {
        if !condition { throw Failure.failed(message) }
    }

    static func main() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("codex-usage-store-" + UUID().uuidString)
        defer { try? fm.removeItem(at: root) }
        let logs = root.appendingPathComponent("sessions")
        let cache = root.appendingPathComponent("cache/index.json")
        try fm.createDirectory(at: logs, withIntermediateDirectories: true)
        let file = logs.appendingPathComponent("rollout-main.jsonl")
        let index = UsageIndex(base: root, cacheURL: cache, home: "/Users/test", zone: .gmt)
        let store = DashboardStore(testIndex: index)
        let stamp = ISO8601DateFormatter().string(from: Date())
        let day = String(stamp.prefix(10))
        func metadata(_ id: String, _ project: String) -> String {
            "{\"type\":\"session_meta\",\"payload\":{\"id\":\"\(id)\",\"cwd\":\"/Users/test/\(project)\"}}\n"
        }
        func usage(_ model: String, _ n: Int) -> String {
            """
            {"type":"turn_context","payload":{"model":"\(model)"}}
            {"timestamp":"\(stamp)","type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":\(n*10),"cached_input_tokens":\(n*5),"output_tokens":\(n)}}}}

            """
        }
        try Data((metadata("one", "alpha") + usage("A", 2)).utf8).write(to: file)
        let started = ProcessInfo.processInfo.systemUptime
        var arrivals = [TimeInterval]()
        store.didRefresh = { arrivals.append(ProcessInfo.processInfo.systemUptime - started) }
        func awaitScan(_ count: Int, by deadline: TimeInterval) throws {
            while arrivals.count < count && ProcessInfo.processInfo.systemUptime < started + deadline {
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
            }
            try check(arrivals.count == count, "Expected \(count) completed scans, got \(arrivals)")
            try check(!store.scanning && store.warnings.isEmpty, "Unexpected scan state: \(store.warnings)")
        }

        store.start()
        store.start() // A repeated start must not create another timer or extra refresh.
        try awaitScan(1, by: 5)
        try check(store.summary?.total.total == 22, "Initial data missing")
        try check(fm.fileExists(atPath: cache.path), "Fixture cache was not written")
        let filter = UsageQuery(period: "7", source: "main", project: "~/alpha", model: "A", day: day)
        store.filter { $0 = filter }
        store.metric = "output"
        store.bars = true
        store.search = "alpha"
        store.page = 2

        // Append to an existing session, then create a second project. No call to refresh().
        let handle = try FileHandle(forWritingTo: file)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data((usage("A", 5) + usage("B", 7)).utf8))
        try handle.close()
        let otherFile = logs.appendingPathComponent("rollout-other.jsonl")
        try Data((metadata("two", "beta") + usage("A", 10)).utf8).write(to: otherFile)
        try awaitScan(2, by: 36)
        try check((29...36).contains(arrivals[1]), "Unexpected timer fire: \(arrivals)")
        try check(store.query == filter, "The automatic refresh changed the query")
        try check(store.search == "alpha" && store.page == 2, "Search or pagination reset")
        try check(store.metric == "output" && store.bars, "Chart selection reset")
        try check(store.snapshot?.sessions.count == 2, "The new session was not loaded")
        try check(store.summary?.total.count == 1 && store.summary?.total.total == 55, "Wrong filtered total")
        try check(store.summary?.days.count == 7 && store.summary?.active == 1, "Incorrect date grouping")
        store.reset()
        try check(store.summary?.total.total == 187, "Unfiltered total did not include all new usage")
        print(String(format: "Store test passed: initial %.3fs, automatic %.3fs. Filtered 22 -> 55, all 187.", arrivals[0], arrivals[1]))
    }
}
