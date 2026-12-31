import Foundation

@main
struct AnalyticsTests {
    static func main() {
        func row(_ day: String, _ model: String, _ n: Int) -> Segment {
            var tokens = Tokens()
            tokens.input = n * 10
            tokens.cached = n * 6
            tokens.output = n
            tokens.reasoning = n / 2
            return Segment(day: day, model: model, tokens: tokens)
        }

        // One session switches models twice, revisits A, then crosses midnight.
        let today = "2024-03-01"
        let first = "2024-02-28"
        let snapshot = Snapshot(today: today, updated: "12:00:00", zone: "Asia/Shanghai", sessions: [
            Session(project: "~/X", rows: [
                row(first, "A", 2), row(today, "A", 1), row(today, "B", 3), row(today, "A", 3)
            ]),
            Session(project: "~/X", kind: "review", rows: [row(today, "C", 1)]),
            Session(project: "~/Y/X", kind: "agent", rows: [row(today, "A", 3)])
        ])
        let q = UsageQuery(period: "all")
        let all = Analytics.summarize(snapshot, q)
        precondition(all.from == first && all.to == today)
        precondition(all.days.map(\.key) == [first, "2024-02-29", today])
        precondition(all.days.map(\.count) == [1, 0, 3] && all.active == 2)
        precondition(all.total.count == 3 && all.total.total == 143)
        precondition(all.total.input == 130 && all.total.fresh == 52 && all.total.cached == 78)
        precondition(all.total.output == 13 && all.total.rate == 60 && all.total.reasoning == 4)
        precondition(all.models.map(\.key) == ["A", "B", "C"])
        precondition(all.models.map(\.count) == [2, 1, 1])
        precondition(all.projects.map(\.key) == ["~/X", "~/Y/X"])
        precondition(all.projects.map(\.count) == [2, 1])
        for breakdown in [all.days, all.models, all.projects] {
            precondition(breakdown.reduce(0) { $0 + $1.total } == all.total.total)
        }

        let month = Analytics.summarize(snapshot, UsageQuery(period: "month", source: "noReview", project: "~/X"))
        precondition(month.days.count == 1 && month.total.total == 77 && month.total.count == 1)
        let filtered = UsageQuery(period: "7", model: "A", day: today)
        let week = Analytics.summarize(snapshot, filtered)
        precondition(week.days.count == 7 && week.from == "2024-02-24" && week.active == 1)
        precondition(week.total.total == 77 && week.days.reduce(0) { $0 + $1.total } == 99)
        let agent = Analytics.summarize(snapshot, UsageQuery(source: "agent"))
        precondition(agent.days.count == 30 && agent.from == "2024-02-01" && agent.total.total == 33)
        precondition(Analytics.summarize(snapshot, UsageQuery(period: "1", source: "review")).total.total == 11)
        precondition(Analytics.summarize(snapshot, UsageQuery(period: "all", source: "main")).total.total == 99)
        let one = Analytics.summarize(snapshot, UsageQuery(period: "custom", from: first, to: first))
        precondition(one.active == 1 && one.days.count == 1 && one.total.total == 22)
        let empty = Analytics.summarize(snapshot, UsageQuery(period: "custom", from: today, to: first))
        precondition(empty.days.isEmpty && empty.total.rate == 0 && empty.total.total == 0)
        let newYear = Snapshot(today: "2026-01-01", updated: "", zone: "America/New_York")
        let days = Analytics.summarize(newYear, UsageQuery(period: "7")).days
        precondition(days.first?.key == "2025-12-26" && days.count == 7)
        precondition(Analytics.summarize(newYear, q).days.count == 1)

        let raw = Analytics.csv(snapshot, q)
        precondition(raw.hasPrefix(L("\"日期\",\"项目目录\"", "\"Date\",\"Project directory\"")))
        precondition(raw.components(separatedBy: "\r\n").count == 6)
        let subset = Analytics.csv(snapshot, filtered)
        precondition(subset.components(separatedBy: "\r\n").count == 3)
        precondition(subset.contains("\"2024-03-01\",\"~/X\",\"A\",\"\(L("主会话", "Main"))\",\"44\",\"40\",\"24\",\"16\",\"4\",\"1\",\"1\""))
        precondition(!subset.contains(L("自动审查", "Auto-review")) && !subset.contains(first))
        let special = Snapshot(today: today, updated: "", zone: "UTC", sessions: [
            Session(project: "  =a,\"b\"\nc", rows: [row(today, "+test", 1)])
        ])
        let escaped = Analytics.csv(special, q)
        precondition(escaped.contains("\"'  =a,\"\"b\"\"\nc\",\"'+test\""))
        print("Analytics tests passed. Date ranges, zero days, session deduplication, filters and CSV verified.")
    }
}
