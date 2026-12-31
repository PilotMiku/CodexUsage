import SwiftUI
import AppKit

private struct Option: Identifiable {
    let id: String
    let title: String
    init(_ id: String, _ title: String) { self.id = id; self.title = title }
}

private let sources = [Option("all","全部会话"), Option("noReview","排除自动审查"),
                       Option("main","主会话"), Option("agent","子代理"), Option("review","自动审查")]

private struct TopBar: View {
    @ObservedObject var store: DashboardStore
    let compact: Bool
    private var periods: [GelChoice] {
        let small: CGFloat = compact ? 49 : 56
        return [GelChoice("1", "今天", small), GelChoice("7", "近 7 天", small + 12),
                GelChoice("30", "近 30 天", small + 22), GelChoice("month", "本月", small),
                GelChoice("all", "全部", small)]
    }

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 9) {
                if !compact {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 46, height: 46)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Codex 用量").font(.system(size: compact ? 17 : 19, weight: .bold))
                    HStack(spacing: 6) {
                        let color = store.warnings.isEmpty ? Color.green : Color.orange
                        Circle().fill(color).frame(width: 7,height: 7).background(color.opacity(0.15), in: Circle().inset(by: -3))
                        Text(store.snapshot.map { "自动更新 · \($0.updated)" } ?? "正在读取本地记录")
                            .font(.system(size: 11)).monospacedDigit().foregroundStyle(.primary.opacity(0.76))
                    }
                }.fixedSize()
            }
            .help("每 30 秒检查一次本地用量，切回窗口时也会刷新")
            .padding(.leading, compact ? 83 : 88)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle()).gesture(WindowDragGesture())

            HStack(spacing: 8) {
                GelSegments(label: "统计日期", choices: periods, value: store.query.period,
                            surface: store.surface, compact: compact, select: store.select)
                Button { store.sheet = .calendar } label: {
                    Image(systemName: "calendar").frame(width: 40, height: 40)
                        .foregroundStyle(store.query.period == "custom" ? Color.blue : Color.primary)
                }
                .buttonStyle(GelButtonStyle()).accessibilityLabel("自定义日期").help("自定义日期 (⌘D)")
            }.disabled(store.snapshot == nil).fixedSize()

            HStack(spacing: compact ? 7 : 10) {
                Spacer(minLength: 0)
                HStack(spacing: 1) {
                    Button(action: store.refresh) {
                        Image(systemName: "arrow.clockwise").frame(width: 39, height: 40)
                            .symbolEffect(.rotate, isActive: store.scanning)
                    }.disabled(store.scanning).accessibilityLabel("立即刷新").help("立即刷新 (⌘R)")
                    Divider().frame(height: 16)
                    Button { store.sheet = .info } label: {
                        Image(systemName: "info.circle").frame(width: 39, height: 40)
                    }.accessibilityLabel("统计说明").help("统计说明 (⌘/)")
                }
                .buttonStyle(GelButtonStyle(grouped: true)).opticalSurface(store.surface, in: Capsule())
                Button(action: store.exportCSV) {
                    HStack(spacing: 7) {
                        Image(systemName: "square.and.arrow.down")
                        if !compact { Text("导出 CSV").font(.system(size: 13, weight: .semibold)) }
                    }.frame(width: compact ? 40 : 119, height: 40)
                }
                .buttonStyle(GelButtonStyle(prominent: true))
                .disabled((store.summary?.total.total ?? 0) == 0)
                .accessibilityLabel("导出 CSV").help("导出 CSV (⌘E)")
            }
            .padding(.trailing, compact ? 16 : 30)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glass).controlSize(.large)
        .frame(height: compact ? 65 : 75)
        .background(Color.clear.contentShape(Rectangle()).gesture(WindowDragGesture()))
    }
}

struct DashboardView: View {
    @ObservedObject var store: DashboardStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func selection(_ key: WritableKeyPath<UsageQuery, String>) -> Binding<String> {
        Binding(get: { store.query[keyPath:key] }, set: { value in store.filter { $0[keyPath:key] = value } })
    }

    var body: some View {
        GeometryReader { window in
            let compact = window.size.width < 1060
            let margin: CGFloat = compact ? 16 : 30
            let width = min(1520, window.size.width - margin * 2)
            let gap: CGFloat = compact ? 12 : 16
            ZStack {
                RibbonBackground(period: store.query.period)
                VStack(spacing: 0) {
                    TopBar(store: store, compact: compact)
                    if let data = store.snapshot, data.sessions.isEmpty {
                        empty(data)
                    } else if let summary = store.summary {
                        content(summary, width: width, gap: gap, compact: compact)
                    } else {
                        ProgressView("正在汇总本地用量…").controlSize(.large)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                if let message = store.message {
                    Text(message).padding(.vertical, 12).padding(.horizontal, 20)
                        .opticalSurface(.hybrid, in: Capsule())
                        .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 28)
                        .allowsHitTesting(false)
                }
            }
        }
        .sheet(item: $store.sheet) { sheet in
            switch sheet {
            case .calendar: DateRangeSheet(store: store)
            case .info: InfoSheet(data: store.snapshot)
            case .recap:
                if let data = store.snapshot { RecapView(data: data, query: store.query) }
            }
        }
    }

    private func empty(_ data: Snapshot) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "chart.bar.xaxis").font(.system(size: 39)).foregroundStyle(.blue)
            Text(data.noFolder ? "还没有找到 Codex 会话" : "暂时没有用量记录").font(.title2.bold())
            if !store.warnings.isEmpty && !data.noFolder {
                Text(store.warnings).foregroundStyle(.secondary)
            }
            Text("在这台 Mac 上使用 Codex 后，新的用量会自动显示在这里。")
            Text("每 30 秒检查一次本地会话和归档日志。").font(.callout).foregroundStyle(.secondary)
            Button("立即刷新", action: store.refresh).buttonStyle(.glassProminent).controlSize(.large)
                .disabled(store.scanning)
        }
        .padding(40)
        .opticalSurface(store.surface, in: RoundedRectangle(cornerRadius: 24))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func content(_ summary: Summary, width: CGFloat, gap: CGFloat, compact: Bool) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: gap) {
                    overview(summary, compact: compact)
                    if !store.warnings.isEmpty {
                        Label(store.warnings, systemImage: "exclamationmark.triangle.fill")
                            .font(.callout).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Metrics(summary: summary, query: store.query,
                            surface: store.surface, compact: compact, gap: gap)
                    HStack(spacing: gap) {
                        let h: CGFloat = compact ? 237 : min(290, max(252, width * 0.205))
                        ContentPanel {
                            TrendPanel(days: summary.days, surface: store.surface, metric: $store.metric, bars: $store.bars,
                                       selected: selection(\.day), reset: store.reset)
                                .frame(height: h).padding(.horizontal, compact ? 15 : 20).padding(.vertical, 14)
                        }
                        ContentPanel {
                            ModelsPanel(models: summary.models, colors: store.colors,
                                        selected: selection(\.model), reset: store.reset)
                                .frame(height: h).padding(.horizontal, compact ? 15 : 20).padding(.vertical, 14)
                        }.frame(width: max(348, (width - gap) * 0.382))
                    }
                    ContentPanel {
                        RankingPanel(projects: summary.projects, search: $store.search, page: $store.page,
                                     onSelect: { key in
                            store.filter { $0.project = $0.project == key ? "" : key }
                            withAnimation(reduceMotion ? nil : .smooth) { proxy.scrollTo("top", anchor: .top) }
                        }, reset: store.reset)
                    }
                    HStack {
                        Label("本地日志 · \(store.snapshot?.zone ?? "")", systemImage: "internaldrive")
                        Spacer()
                        Text("仅统计本机记录，用量不代表实际账单")
                    }.font(.system(size: 12)).foregroundStyle(.secondary).padding(.horizontal, 6)
                }
                .padding(.top, 3).padding(.bottom, 26)
                .frame(width: width)
                .frame(maxWidth: .infinity)
                .id("top")
            }
            .onChange(of: store.query.period) { proxy.scrollTo("top", anchor: .top) }
            .onChange(of: store.query.from) { proxy.scrollTo("top", anchor: .top) }
            .onChange(of: store.query.to) { proxy.scrollTo("top", anchor: .top) }
        }
    }

    private func overview(_ summary: Summary, compact: Bool) -> some View {
        let q = store.query
        let date = (summary.from == summary.to ? summary.from : "\(summary.from) – \(summary.to)")
            .replacingOccurrences(of: "-", with: ".")
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 15) {
                Text("用量概览").font(.system(size: compact ? 21 : 24, weight: .bold))
                Text(date).font(.system(size: 13, weight: .medium)).monospacedDigit()
                    .foregroundStyle(.primary.opacity(0.72))
                Spacer()
                Button { store.sheet = .recap } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "sparkles").font(.system(size: 15,weight: .medium))
                        Text("用量回顾").font(.system(size: 13,weight: .semibold))
                    }
                    .frame(width: 113,height: 38)
                    .background(LinearGradient(colors: [Color.indigo.opacity(0.32), Color.purple.opacity(0.4)],
                                               startPoint: .leading, endPoint: .trailing), in: Capsule())
                }
                .buttonStyle(GelButtonStyle(prominent: true, accent: .indigo))
                .accessibilityIdentifier("recap.open")
                .help("按年份或当前筛选查看用量回顾 (⌘Y)")
                Menu {
                    Picker("会话类型", selection: selection(\.source)) {
                        ForEach(sources) { source in Text(source.title).tag(source.id) }
                    }.pickerStyle(.inline)
                } label: {
                    HStack(spacing: 9) {
                        Image(systemName: "line.3.horizontal.decrease")
                        Text(sources.first { $0.id == q.source }?.title ?? "全部会话")
                        Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
                    }.font(.system(size: 13, weight: .medium)).padding(.horizontal, 5).frame(height: 24)
                }
                .menuStyle(.button).buttonStyle(.glass).controlSize(.large).menuIndicator(.hidden)
                .accessibilityLabel("会话类型")
            }.frame(height: compact ? 35 : 42)
            if !q.project.isEmpty || !q.model.isEmpty || !q.day.isEmpty || q.source != "all" {
                HStack(spacing: 9) {
                    if !q.day.isEmpty { chip(q.day, icon: "calendar", key: \.day) }
                    if !q.model.isEmpty { chip(q.model, icon: "cpu", key: \.model) }
                    if !q.project.isEmpty { chip(q.project == "~" ? "主目录" : q.project, icon: "folder", key: \.project) }
                    Button("清除筛选") {
                        store.filter { $0.source = "all"; $0.model = ""; $0.day = ""; $0.project = "" }
                    }.buttonStyle(.plain).fontWeight(.medium).fixedSize()
                }
            }
        }
    }

    private func chip(_ text: String, icon: String, key: WritableKeyPath<UsageQuery, String>) -> some View {
        Button { selection(key).wrappedValue = "" } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                Text(text).lineLimit(1).truncationMode(.middle)
                Image(systemName: "xmark").font(.system(size: 10,weight: .semibold))
            }
        }.buttonStyle(.glass).buttonBorderShape(.capsule).help("取消筛选 \(text)")
    }
}

private struct DateRangeSheet: View {
    @ObservedObject var store: DashboardStore
    @State private var start: Date
    @State private var end: Date
    @Environment(\.dismiss) private var dismiss
    private let format = Date.ISO8601FormatStyle(timeZone: .autoupdatingCurrent).year().month().day()
    private let today = Date()

    init(store: DashboardStore) {
        self.store = store
        _start = State(initialValue: (try? format.parse(store.summary?.from ?? "")) ?? today)
        _end = State(initialValue: (try? format.parse(store.summary?.to ?? "")) ?? today)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("自定义日期").font(.title2.bold())
            HStack(alignment: .top, spacing: 22) {
                dateColumn("开始日期", selection: $start)
                Divider()
                dateColumn("结束日期", selection: $end)
            }.fixedSize()
            if format.format(start) > format.format(end) {
                Text("结束日期应晚于或等于开始日期").foregroundStyle(.red)
            }
            HStack {
                Spacer()
                Button("取消") { dismiss() }.buttonStyle(.glass).keyboardShortcut(.cancelAction)
                Button("应用") {
                    store.filter {
                        $0.period = "custom"; $0.day = ""
                        $0.from = format.format(start); $0.to = format.format(end)
                    }
                    dismiss()
                }.buttonStyle(.glassProminent).keyboardShortcut(.defaultAction)
                    .disabled(format.format(start) > format.format(end))
            }
        }.padding(26).fixedSize().controlSize(.large)
    }

    private func dateColumn(_ title: String, selection: Binding<Date>) -> some View {
        VStack(spacing: 12) {
            DatePicker(title, selection: selection, in: ...today, displayedComponents: .date)
                .datePickerStyle(.field)
            DatePicker(title, selection: selection, in: ...today, displayedComponents: .date)
                .datePickerStyle(.graphical).labelsHidden()
        }
    }
}

private struct InfoSheet: View {
    let data: Snapshot?
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("统计说明").font(.title2.bold())
            Text("本地数据").font(.headline)
            Text("读取 Codex 的 sessions 和 archived_sessions 日志。打开时每 30 秒检查一次，也可以按 ⌘R 刷新。仅统计本机可用的记录，无法据此推算订阅余量或费用。")
            Text("用量口径").font(.headline)
            Text("Token 总量为输入与输出之和。输入包含缓存，输出包含推理。缓存命中率为缓存输入占全部输入的比例。日均包含没有记录的日期。")
            Text("按本地时区分日，项目取会话的起始工作目录。跨天会话在所选范围内只计一次。")
            if let data, data.forks > 0 {
                Text("全部本地记录中，已从 \(data.forks) 个分支会话扣除继承的 \(UsageText.number(data.excluded)) 个 Token。")
            }
            Text("筛选与导出").font(.headline)
            Text("点选趋势图日期、模型或项目可交叉筛选。搜索只影响排行显示。CSV 包含筛选范围内的项目路径，分享前请检查。")
            HStack {
                Spacer()
                Button("完成") { dismiss() }.buttonStyle(.glassProminent).controlSize(.large)
                    .keyboardShortcut(.defaultAction)
            }
        }.lineSpacing(3).fixedSize(horizontal: false, vertical: true).padding(26).frame(width: 466)
    }
}
