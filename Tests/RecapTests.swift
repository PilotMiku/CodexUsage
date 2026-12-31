import Foundation

@main
struct RecapTests {
    static func main() {
        let today = "2026-01-03"
        func row(_ day: String, _ amount: Int, _ model: String = "private-model") -> Segment {
            var usage = Tokens()
            usage.input = amount
            return Segment(day: day, model: model, tokens: usage)
        }
        func snapshot(_ sessions: [Session]) -> Snapshot {
            Snapshot(today: today, updated: "", zone: "Asia/Shanghai", sessions: sessions)
        }
        let all = UsageQuery(period: "all")
        let empty = snapshot([])
        let none = Recap(empty, year: 2026, query: all)
        precondition(Recap.years(in: empty) == [2026])
        precondition(none.summary.days.count == 3 && none.summary.active == 0)
        precondition(none.peak == nil && none.firstDay.isEmpty && none.lastDay.isEmpty)
        precondition(none.longest == 0 && none.streakStart.isEmpty && none.streakEnd.isEmpty)
        precondition(none.peakShare == 0 && none.topProjectShare == 0 && none.topModelShare == 0)

        let path = "~/private-root"
        let data = snapshot([
            Session(project: path, rows: [
                row("2023-12-31", 7), row("2024-02-28", 9), row("2024-02-29", 10), row("2024-03-01", 8),
                row("2024-12-31", 20), row("2025-12-31", 20), row("2026-01-01", 8),
                row("2026-01-01", 11, "other-model"), row("2026-01-01", 1), row("2026-01-02", 5)
            ]),
            Session(project: path, kind: "review", rows: [row("2026-01-01", 10)]),
            Session(project: "~/private-second", rows: [row("2026-01-01", 5)]),
            Session(project: path, rows: [row("2026-01-04", 1000), row("2027-01-01", 1000)])
        ])
        precondition(Recap.years(in: data) == [2026, 2025, 2024, 2023])
        let pastOnly = snapshot([Session(rows: [row("2023-03-23", 1), row("2023-04-07", 2)])])
        precondition(Recap.years(in: pastOnly) == [2026, 2023])
        precondition(Recap(pastOnly, year: 2026, query: all).peak == nil)
        let selected = UsageQuery(period: "7", source: "main", project: path,
                                  model: "private-model", day: "2026-01-01")
        let one = Recap(data, year: nil, query: selected)
        precondition(one.summary.from == selected.day && one.summary.to == selected.day)
        precondition(one.summary.days.count == 1 && one.summary.total.count == 1)
        precondition(one.summary.total.total == 9 && one.peak?.total == 9 && one.longest == 1)
        precondition(one.peakShare == 100 && one.topProjectShare == 100 && one.topModelShare == 100)
        var noActivity = selected
        noActivity.day = today
        let gap = Recap(data, year: nil, query: noActivity)
        precondition(gap.summary.days.count == 1 && gap.summary.active == 0 && gap.peak == nil)

        // A year recap ignores all dashboard filters, excludes future segments,
        // and counts the multi-model, multi-day session only once.
        let current = Recap(data, year: 2026, query: selected)
        precondition(current.summary.from == "2026-01-01" && current.summary.to == today)
        precondition(current.summary.total.total == 40 && current.summary.total.count == 3)
        precondition(current.summary.days.map(\.total) == [35, 5, 0])
        precondition(current.firstDay == "2026-01-01" && current.lastDay == "2026-01-02")
        precondition(current.peakShare == 87.5 && current.topProjectShare == 87.5 && current.topModelShare == 72.5)
        let leap = Recap(data, year: 2024, query: selected)
        precondition(leap.summary.days.count == 366 && leap.summary.total.total == 47)
        precondition(leap.longest == 3 && leap.streakStart == "2024-02-28" && leap.streakEnd == "2024-03-01")
        precondition(leap.firstDay == "2024-02-28" && leap.lastDay == "2024-12-31")
        precondition(leap.peak?.key == "2024-12-31")
        let across = Recap(data, year: nil, query: UsageQuery(period: "7", source: "noReview"))
        precondition(across.summary.total.count == 2 && across.summary.total.total == 50)
        precondition(across.longest == 3 && across.streakStart == "2025-12-31" && across.streakEnd == "2026-01-02")

        func pattern(_ amounts: [Int], projects: Int = 1, models: Int = 1) -> Recap {
            let samples = amounts.enumerated().compactMap { i, n -> Session? in
                guard n > 0 else { return nil }
                let day = String(format: "2025-02-%02d", i + 1)
                return Session(project: path + String(i % projects),
                               rows: [row(day, n, "private-model" + String(i % models))])
            }
            return Recap(snapshot(samples), year: 2025, query: all)
        }
        let tied = pattern([1, 3, 0, 3, 1])
        precondition(tied.longest == 2 && tied.streakStart == "2025-02-01" && tied.streakEnd == "2025-02-02")
        precondition(tied.peak?.key == "2025-02-02")
        let variants = [
            none, one, pattern([1, 8, 1]), pattern([1, 1, 1, 1, 1, 1, 1]),
            pattern([1, 1, 1], projects: 3), pattern([1, 1, 1], models: 3),
            current, tied, pattern([1, 0, 1])
        ]
        precondition(Set(variants.map(\.persona)).count == variants.count)
        if L10n.isEnglish {
            precondition(Set(variants.map(\.persona)) == [
                "Fresh Start", "One-Day Story", "Sprinter", "Marathoner", "Project Explorer",
                "Model Explorer", "Specialist", "Steady Builder", "At Your Own Pace"
            ])
            precondition(Recap.dayLabel("2024-02-29", full: true) == "Feb 29, 2024")
            precondition(Recap.dayLabel("2024-02-29", full: false) == "Feb 29")
            precondition(one.verdict.contains("1 model across 1 session and 1 project"))
            precondition(variants[3].verdict.contains("7 days in a row"))
            precondition(across.persona == "Sprinter" && across.verdict.contains("Jan 1, 2026"), across.verdict)
            precondition(Recap.rateLabel(0.023) == "less than 0.1%")
            precondition(Recap.rateLabel(99.98) == "more than 99.9%")
        } else {
            precondition(one.persona == "单日记录者")
            precondition(Recap.dayLabel("2024-02-29", full: true) == "2024 年 2 月 29 日")
            precondition(Recap.dayLabel("2024-02-29", full: false, spaced: false) == "2月29日")
        }
        for recap in variants + [across, leap] {
            if L10n.isEnglish {
                precondition(recap.persona.allSatisfy(\.isASCII))
                precondition(recap.verdict.allSatisfy(\.isASCII), recap.verdict)
                precondition(recap.verdict.count <= 175, recap.verdict)
                precondition(recap.verdict.components(separatedBy: ". ").count == 2, recap.verdict)
            } else {
                precondition((3...7).contains(recap.persona.count))
                precondition((45...75).contains(recap.verdict.count), recap.verdict)
                precondition(recap.verdict.filter { $0 == "。" }.count == 2)
            }
            precondition(!recap.verdict.contains("private") && !recap.verdict.contains(where: { ":;：；".contains($0) }))
        }
        print("Recap tests passed · year bounds, selected day, filters, deduplication, leap days, ties, streaks, shares and local feedback")
    }
}
