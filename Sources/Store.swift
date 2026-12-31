import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum DashboardGlass: String, CaseIterable, Identifiable {
    case liquid, hybrid, frosted
    var id: String { rawValue }
    static let key = "DashboardGlassSurface"
    var name: String {
        switch self {
        case .liquid: "通透"
        case .hybrid: "标准"
        case .frosted: "磨砂"
        }
    }
    static var initial: DashboardGlass {
        #if CHECK
        let value = ProcessInfo.processInfo.environment["CODEX_USAGE_GLASS"]
        #else
        let value = UserDefaults.standard.string(forKey: key)
        #endif
        return value.flatMap(Self.init(rawValue:)) ?? .hybrid
    }
}

enum DashboardSheet: String, Identifiable {
    case calendar, info, recap
    var id: String { rawValue }
}

enum UsageText {
    static func number(_ n: Int) -> String {
        n.formatted(.number.grouping(.automatic).locale(Locale(identifier:"zh_CN")))
    }

    static func split(_ n: Int) -> (String, String) {
        guard n >= 10000 else { return (number(n), "") }
        let divisor = n >= 100_000_000 ? 100_000_000 : 10_000
        let value = Double(n) / Double(divisor)
        return (value.formatted(.number.grouping(.never).precision(.fractionLength(0...2))), divisor == 10000 ? "万" : "亿")
    }

    static func compact(_ n: Int) -> String {
        let (value, unit) = split(n)
        return value + (unit.isEmpty ? "" : " " + unit)
    }
}

private actor LogReader {
    private var index: UsageIndex?
    init(index: UsageIndex? = nil) { self.index = index }
    func read() -> Snapshot {
        let current = index ?? UsageIndex.local()
        index = current
        return current.scan()
    }
}

@MainActor
final class DashboardStore: ObservableObject {
    @Published private(set) var snapshot: Snapshot?
    @Published private(set) var summary: Summary?
    @Published private(set) var query = UsageQuery()
    @Published private(set) var scanning = false
    @Published var surface = DashboardGlass.initial
    @Published var sheet: DashboardSheet?
    @Published var metric = "total"
    @Published var bars = false
    @Published var search = ""
    @Published var page = 1
    @Published var message: String?
    private(set) var colors: [String: Color] = [:]
    #if CHECK
    private let reader: LogReader
    init(testIndex: UsageIndex? = nil) { reader = LogReader(index: testIndex) }
    #else
    private let reader = LogReader()
    #endif
    private var timer: Timer?
    private var notice: Task<Void, Never>?
    weak var window: NSWindow?
    #if CHECK
    var didRefresh: (() -> Void)?
    #endif

    var warnings: String {
        guard let data = snapshot else { return "" }
        var notes: [String] = []
        if data.noFolder { notes.append("未找到本机 Codex 会话目录。") }
        if data.skipped > 0 { notes.append("\(data.skipped) 个文件或目录暂时无法读取。") }
        if data.malformed > 0 { notes.append("已略过 \(data.malformed) 条格式异常的记录。") }
        if data.cacheError { notes.append("缓存未能写入，下次启动将重新索引。") }
        return notes.joined(separator:" ")
    }

    func start() {
        guard timer == nil else { return }
        let clock = Timer(timeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        clock.tolerance = 0.5
        timer = clock
        RunLoop.main.add(clock, forMode:.common)
        refresh()
    }

    func refresh() {
        guard !scanning else { return }
        scanning = true
        Task {
            let update = await reader.read()
            receive(update)
            scanning = false
            #if CHECK
            didRefresh?()
            #endif
        }
    }

    func receive(_ update: Snapshot) {
        snapshot = update
        var entire = UsageQuery()
        entire.period = "all"
        let models = Analytics.summarize(update, entire).models
        let palette = [Color(red:0.04,green:0.49,blue:1), .teal, .purple, .orange, .pink, .cyan, .indigo, .mint, .yellow, .brown]
        for model in models where colors[model.key] == nil {
            colors[model.key] = palette[colors.count % palette.count]
        }
        let newResult = Analytics.summarize(update, query)
        if !query.day.isEmpty && (query.day < newResult.from || query.day > newResult.to) {
            query.day = ""
            summary = Analytics.summarize(update, query)
        } else {
            summary = newResult
        }
    }

    func filter(_ change: (inout UsageQuery) -> Void) {
        var next = query
        change(&next)
        query = next
        search = ""
        page = 1
        if let snapshot { summary = Analytics.summarize(snapshot, next) }
    }

    func select(_ period: String) {
        filter { $0.period = period; $0.day = "" }
    }

    func reset() {
        metric = "total"
        filter { $0 = UsageQuery(); $0.period = "all" }
    }

    func exportCSV() {
        guard let snapshot, let window, let result = summary, result.total.total > 0 else { return }
        let csv = "\u{FEFF}" + Analytics.csv(snapshot, query)
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "Codex-用量-\(result.from)-\(result.to).csv"
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            do {
                try csv.write(to: url, atomically: true, encoding: .utf8)
                self?.notify("已保存 CSV 文件")
            } catch {
                NSAlert(error: error).runModal()
            }
        }
    }

    func notify(_ text: String) {
        notice?.cancel()
        message = text
        notice = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.4))
            if !Task.isCancelled { self?.message = nil }
        }
    }
}
