import Foundation

/// A single, immutable set of results for every page of a usage retrospective.
struct Recap {
    let summary: Summary
    let peak: Bucket?
    let longest: Int
    let streakStart: String
    let streakEnd: String
    let firstDay: String
    let lastDay: String
    let persona: String
    let verdict: String

    var topProjectShare: Double { Self.share(summary.projects.first, in: summary) }
    var topModelShare: Double { Self.share(summary.models.first, in: summary) }
    var peakShare: Double { Self.share(peak, in: summary) }

    static func years(in data: Snapshot) -> [Int] {
        var years = Set<Int>()
        if let current = Int(data.today.prefix(4)) { years.insert(current) }
        for session in data.sessions {
            for row in session.rows where row.tokens.total > 0 && row.day <= data.today {
                if let year = Int(row.day.prefix(4)) { years.insert(year) }
            }
        }
        return years.sorted(by: >)
    }

    init(_ data: Snapshot, year: Int?, query: UsageQuery) {
        var scope = query
        if let year {
            // Year mode always includes all local activity in that calendar year.
            let prefix = String(year)
            scope = UsageQuery(period: "custom", from: prefix + "-01-01",
                               to: min(prefix + "-12-31", data.today))
        }
        var result = Analytics.summarize(data, scope)
        if !scope.day.isEmpty {
            // The dashboard intentionally retains surrounding days for its chart.
            // They must never affect the peak, streak or timeline in a day recap.
            result.days = result.days.filter { $0.key == scope.day }
            result.from = scope.day
            result.to = scope.day
        }
        summary = result

        // Analytics inserts zero days between dates, including at DST boundaries.
        // Ties for the daily peak and longest streak both favor the first occurrence.
        var top: Bucket?
        var run = 0, best = 0
        var start = "", end = ""
        for (index, bucket) in result.days.enumerated() {
            guard bucket.total > 0 else { run = 0; continue }
            if bucket.total > (top?.total ?? 0) { top = bucket }
            run += 1
            if run > best {
                best = run
                start = result.days[index + 1 - run].key
                end = bucket.key
            }
        }
        peak = top
        longest = best
        streakStart = start
        streakEnd = end
        firstDay = result.days.first { $0.total > 0 }?.key ?? ""
        lastDay = result.days.last { $0.total > 0 }?.key ?? ""
        (persona, verdict) = Self.describe(result, peak: top, longest: best, start: start, end: end)
    }

    private static func share(_ bucket: Bucket?, in summary: Summary) -> Double {
        guard let bucket, summary.total.total > 0 else { return 0 }
        return 100 * Double(bucket.total) / Double(summary.total.total)
    }

    /// Day labels are already local civil dates. Formatting in GMT avoids changing the day.
    static func dayLabel(_ day: String, full: Bool, spaced: Bool = true) -> String {
        if L10n.isEnglish {
            let iso = Date.ISO8601FormatStyle(timeZone: .gmt).year().month().day()
            guard let parsed = try? iso.parse(day) else { return day }
            let style = Date.FormatStyle(locale: L10n.locale, calendar: Calendar(identifier: .gregorian),
                                         timeZone: .gmt).month(.abbreviated).day()
            return (full ? style.year() : style).format(parsed)
        }
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return day }
        let gap = spaced ? " " : ""
        let prefix = full ? "\(parts[0])\(gap)年\(gap)" : ""
        return "\(prefix)\(parts[1])\(gap)月\(gap)\(parts[2])\(gap)日"
    }

    static func rateLabel(_ rate: Double, compact: Bool = false) -> String {
        if rate > 0 && rate < 0.1 { return L(compact ? "不到 0.1%" : "不足 0.1%", "less than 0.1%") }
        if rate >= 99.95 && rate < 100 { return L("超过 99.9%", "more than 99.9%") }
        return rate.formatted(.number.locale(L10n.locale).precision(.fractionLength(0...1))) + "%"
    }

    private static func describe(_ s: Summary, peak: Bucket?, longest: Int, start: String, end: String) -> (String, String) {
        guard let peak else {
            return (L("静待开篇", "Fresh Start"),
                    L("这段时间里，本机还没有符合条件的用量记录。试试扩大日期范围或清除筛选，等有了记录再来看看你的使用节奏。",
                      "No local records match this selection. Try a wider date range or clear your filters."))
        }
        func date(_ day: String) -> String {
            dayLabel(day, full: s.from.prefix(4) != s.to.prefix(4), spaced: false)
        }
        func percent(_ total: Int) -> String {
            rateLabel(100 * Double(total) / Double(s.total.total), compact: true)
        }

        // Only describe observed activity. Volume is not a score for productivity.
        if s.active == 1 {
            return (L("单日记录者", "One-Day Story"),
                    L("\(date(peak.key))这天，\(peak.count) 个会话涉及 \(s.projects.count) 个项目、\(s.models.count) 个模型。范围内只有这一天有记录，可以把它留作下次回顾的起点。",
                      "\(date(peak.key)) was your only active day. You used \(L10n.count(s.models.count, "model")) across \(L10n.count(peak.count, "session")) and \(L10n.count(s.projects.count, "project"))."))
        }
        if s.active >= 3 && share(peak, in: s) >= 45 {
            return (L("集中冲刺者", "Sprinter"),
                    L("\(s.active) 个活跃日里，单是\(date(peak.key))就占了总用量的 \(percent(peak.total))。这一天有 \(peak.count) 个会话，想了解用量为何集中，可以从这一天看起。",
                      "You used Codex on \(s.active) days. On \(date(peak.key)) alone, you used \(percent(peak.total)) of your tokens across \(L10n.count(peak.count, "session"))."))
        }
        if longest >= 7 {
            let run = s.days.drop(while: { $0.key != start }).prefix(longest)
            let total = run.reduce(0) { $0 + $1.total }
            return (L("长跑选手", "Marathoner"),
                    L("\(date(start))至\(date(end))，你一连 \(longest) 天都在使用 Codex。这段最长的连续活跃期贡献了总用量的 \(percent(total))。",
                      "From \(date(start)) to \(date(end)), you used Codex \(longest) days in a row. That streak accounted for \(percent(total)) of your tokens."))
        }
        if s.projects.count >= 2, let project = s.projects.first, share(project, in: s) >= 75 {
            return (L("项目深耕者", "Specialist"),
                    L("这 \(s.projects.count) 个项目中，排在首位的项目占了总用量的 \(percent(project.total))。\(s.total.count) 个会话里有 \(project.count) 个来自这里，你的用量有一条清晰的主线。",
                      "One of your \(s.projects.count) projects used \(percent(project.total)) of your tokens. It also accounted for \(project.count) of your \(L10n.count(s.total.count, "session"))."))
        }
        if s.projects.count >= 3, let project = s.projects.first, share(project, in: s) <= 50 {
            return (L("多线探索者", "Project Explorer"),
                    L("\(s.active) 个活跃日里，\(s.total.count) 个会话分布在 \(s.projects.count) 个项目中。用量最多的项目占 \(percent(project.total))，其他项目合起来也撑起了至少一半的用量。",
                      "You worked on \(s.projects.count) projects across \(L10n.count(s.total.count, "session")). Your busiest project used \(percent(project.total)) of your tokens."))
        }
        if s.models.count >= 3, let model = s.models.first, share(model, in: s) <= 65 {
            return (L("模型探索者", "Model Explorer"),
                    L("在这 \(s.active) 个活跃日里，记录中出现了 \(s.models.count) 个模型。用量前两位的模型分别占 \(percent(model.total)) 和 \(percent(s.models[1].total))，可以分别看看它们在哪几天最活跃。",
                      "You used \(s.models.count) models over \(s.active) active days. Your top two models accounted for \(percent(model.total)) and \(percent(s.models[1].total)) of your tokens."))
        }
        if longest >= 2 {
            return (L("稳步前行者", "Steady Builder"),
                    L("\(s.active) 个活跃日中，最长的连续记录有 \(longest) 天，从\(date(start))开始。\(date(peak.key))是高峰日，占总用量的 \(percent(peak.total))。",
                      "Your longest streak lasted \(longest) days, starting on \(date(start)). Your busiest day was \(date(peak.key)), with \(percent(peak.total)) of your tokens."))
        }
        return (L("间歇探索者", "At Your Own Pace"),
                L("这 \(s.active) 个活跃日之间都至少隔了一天，呈现出间歇使用的节奏。\(date(peak.key))的用量最高，\(peak.count) 个会话占了总用量的 \(percent(peak.total))。",
                  "You took a break between each of your \(s.active) active days. On \(date(peak.key)), your busiest day, you used \(percent(peak.total)) of your tokens."))
    }
}
