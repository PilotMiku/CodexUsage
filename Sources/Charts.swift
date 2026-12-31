import SwiftUI

private enum TrendMetric: String, CaseIterable {
    case total, input, fresh, output, reasoning, rate, count

    var title: String {
        switch self {
        case .total: "Token 总量"
        case .input: "输入 Token"
        case .fresh: "未缓存输入"
        case .output: "输出 Token"
        case .reasoning: "推理 Token"
        case .rate: "缓存命中率"
        case .count: "活跃会话"
        }
    }
    func value(_ row: Bucket) -> Double? {
        switch self {
        case .total: Double(row.total)
        case .input: Double(row.input)
        case .fresh: Double(row.fresh)
        case .output: Double(row.output)
        case .reasoning: Double(row.reasoning)
        case .rate: row.input == 0 ? nil : row.rate
        case .count: Double(row.count)
        }
    }
    func label(_ n: Double) -> String {
        if self == .rate { return n.formatted(.number.precision(.fractionLength(0...2))) + "%" }
        return chartNumber(n)
    }
}

private func chartNumber(_ n: Double) -> String {
    let scale = n >= 1e8 ? 1e8 : n >= 1e4 ? 1e4 : 1
    let suffix = scale == 1e8 ? " 亿" : scale == 1e4 ? " 万" : ""
    return (n / scale).formatted(.number.precision(.fractionLength(0...2))) + suffix
}

private struct EmptyChart: View {
    let reset: () -> Void
    var body: some View {
        VStack(spacing: 8) {
            Text("当前范围没有用量记录").foregroundStyle(.secondary)
            Button("查看全部用量", action: reset).buttonStyle(.link)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct TrendPanel: View {
    let days: [Bucket]
    let surface: DashboardGlass
    @Binding var metric: String
    @Binding var bars: Bool
    @Binding var selected: String
    let reset: () -> Void
    @State private var hover: Int?
    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) private var reducedMotion

    private var series: TrendMetric { TrendMetric(rawValue: metric) ?? .total }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Text("每日趋势").font(.system(size: 17, weight: .semibold))
                Spacer(minLength: 4)
                Menu {
                    Picker("趋势指标", selection: $metric) {
                        ForEach(TrendMetric.allCases, id: \.self) { item in
                            Text(item.title).tag(item.rawValue)
                        }
                    }.pickerStyle(.inline)
                } label: {
                    HStack(spacing: 8) {
                        Text(series.title).fontWeight(.medium)
                        Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
                    }.padding(.horizontal, 4)
                }
                .menuStyle(.button).buttonStyle(.glass).menuIndicator(.hidden)
                .controlSize(.large).accessibilityLabel("趋势指标，" + series.title)
                GelSegments(label: "图表类型", choices: [
                    GelChoice("line", "折线图", 44, "chart.xyaxis.line"),
                    GelChoice("bars", "柱状图", 44, "chart.bar.fill")
                ], value: bars ? "bars" : "line", surface: surface) { bars = $0 == "bars" }
            }.frame(height: 36)
            if days.contains(where: { $0.total > 0 }) {
                plot
            } else {
                EmptyChart(reset: reset)
            }
        }.onChange(of: days.first?.key) { hover = nil }
         .onChange(of: days.last?.key) { hover = nil }
    }

    private func pick(_ index: Int) {
        guard days.indices.contains(index) else { return }
        selected = selected == days[index].key ? "" : days[index].key
    }

    private var plot: some View {
        GeometryReader { bounds in
            let chart = DailyPlot(rows: days, metric: series, bars: bars, size: bounds.size)
            let marked = days.firstIndex { $0.key == selected }
            let cursor = hover.flatMap { days.indices.contains($0) ? $0 : nil }
            // A timer refresh with the same dates should never replay the entrance.
            let change = reducedMotion ? [] : [metric, days.first?.key ?? "", days.last?.key ?? ""]
            KeyframeAnimator(initialValue: CGFloat(1), trigger: change) { rise in
                TrendInk(chart: chart, cursor: cursor ?? marked, mix: chart.bars ? 1 : 0,
                         rise: reducedMotion || cursor != nil ? 1 : rise)
                    .animation(reducedMotion ? nil : .spring(duration: 0.46, bounce: 0.32), value: chart.bars)
            } keyframes: { _ in
                KeyframeTrack {
                    MoveKeyframe(0.48)
                    CubicKeyframe(1.045, duration: 0.22)
                    CubicKeyframe(0.981, duration: 0.12)
                    CubicKeyframe(1, duration: 0.16)
                }
            }
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let point): hover = chart.index(at: point.x)
                    case .ended: hover = nil
                    }
                }
                .onTapGesture { location in
                    focused = true
                    pick(chart.index(at: location.x))
                }
                .focusable()
                .focused($focused)
                .focusEffectDisabled()
                .overlay {
                    if focused {
                        RoundedRectangle(cornerRadius: 10).strokeBorder(.blue.opacity(0.45),lineWidth:1.3)
                            .padding(-3).allowsHitTesting(false)
                    }
                }
                .onKeyPress(keys: [.leftArrow, .rightArrow, .return, .escape]) { key in
                    let anchor = cursor ?? marked ?? days.count - 1
                    switch key.key {
                    case .leftArrow: hover = max(0, anchor - 1)
                    case .rightArrow: hover = min(days.count - 1, anchor + 1)
                    case .return: pick(anchor)
                    default: hover = nil; selected = ""
                    }
                    return .handled
                }
                .onChange(of: focused) { if !focused { hover = nil } }
                .accessibilityLabel("每日趋势，" + series.title)
                .accessibilityValue(chart.description(cursor ?? marked ?? chart.peak))
                .accessibilityHint("左右键选择日期，回车筛选，退出键清除筛选")
                .accessibilityAdjustableAction { direction in
                    let next = (cursor ?? marked ?? chart.peak) + (direction == .increment ? 1 : -1)
                    hover = min(days.count - 1, max(0, next))
                }
                .accessibilityAction { pick(cursor ?? marked ?? chart.peak) }
            if let cursor {
                let x = chart.x(cursor)
                DayDetails(day: days[cursor], selected: marked == cursor)
                    .transition(.scale(scale: 0.88).combined(with: .opacity))
                    .position(x: x > bounds.size.width / 2 ? x - 111 : x + 111, y: bounds.size.height / 2)
                    .allowsHitTesting(false)
            }
        }
        .animation(reducedMotion ? nil : .spring(duration: 0.24, bounce: 0.26), value: hover != nil)
    }
}

// SwiftUI interpolates one scalar so a second press can reverse the morph in flight.
private struct TrendInk: View, Animatable {
    let chart: DailyPlot
    let cursor: Int?
    var mix: CGFloat
    let rise: CGFloat

    var animatableData: CGFloat {
        get { mix }
        set { mix = newValue }
    }

    var body: some View {
        Canvas { context, _ in
            chart.draw(&context, cursor: cursor, mix: mix, rise: rise)
        }
    }
}

private struct DayDetails: View {
    let day: Bucket
    let selected: Bool

    private func item(_ label: String, _ value: String) -> some View {
        HStack { Text(label).foregroundStyle(.secondary); Spacer(); Text(value) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(day.key).foregroundStyle(.secondary)
            Text(day.total.formatted() + " Token").font(.system(size: 15, weight: .semibold))
            item("缓存输入", day.cached.formatted())
            item("未缓存输入", day.fresh.formatted())
            item("输出", day.output.formatted())
            item("其中推理", day.reasoning.formatted())
            item("缓存命中率", day.input == 0 ? "—" : TrendMetric.rate.label(day.rate))
            item("会话数", day.count.formatted())
            Text(selected ? "点击取消日期筛选" : "点击查看这一天").font(.caption).foregroundStyle(.secondary)
        }
        .font(.system(size: 11.5)).monospacedDigit().lineLimit(1)
        .padding(.horizontal, 14).padding(.vertical, 10).frame(width: 194)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
    }
}

private struct DailyPlot {
    let rows: [Bucket]
    let metric: TrendMetric
    let values: [Double?]
    let bars: Bool
    let plot: CGRect
    let peak: Int
    let maximum: Double
    let step: CGFloat

    init(rows: [Bucket], metric: TrendMetric, bars: Bool, size: CGSize) {
        let values = rows.map(metric.value)
        let high = values.compactMap { $0 }.max() ?? 0
        self.rows = rows
        self.metric = metric
        self.values = values
        self.bars = bars || rows.count == 1
        self.peak = values.firstIndex(of: high) ?? 0
        self.plot = CGRect(x: 54, y: 22, width: max(1, size.width - 73), height: max(1, size.height - 48))
        // Keep the data centres and hit areas fixed throughout the line/bar morph.
        self.step = plot.width / CGFloat(max(1, rows.count))
        let base: Double = pow(10.0, floor(log10(max(1.0, high / 4))))
        let factors: [Double] = [1, 1.25, 1.5, 2, 2.5, 3, 4, 5, 6, 8, 10]
        let factor = factors.first { candidate in
            let value = candidate * base
            return value >= high / 4 && value.rounded() == value
        } ?? 10
        self.maximum = metric == .rate ? 100 : 4 * base * factor
    }
    func x(_ index: Int) -> CGFloat {
        plot.minX + (CGFloat(index) + 0.5) * step
    }
    private func y(_ value: Double) -> CGFloat {
        plot.maxY - plot.height * CGFloat(value / maximum)
    }
    func index(at coordinate: CGFloat) -> Int {
        min(rows.count - 1, max(0, Int(((coordinate - x(0)) / step).rounded())))
    }
    func description(_ index: Int) -> String {
        rows[index].key + "，" + (values[index].map(metric.label) ?? "无输入")
    }
    private func point(_ index: Int) -> CGPoint {
        CGPoint(x: x(index), y: y(values[index] ?? 0))
    }

    func draw(_ context: inout GraphicsContext, cursor: Int?, mix: CGFloat, rise: CGFloat) {
        for i in 0...4 {
            let value = maximum * Double(i) / 4
            let pos = y(value)
            var path = Path()
            path.move(to: CGPoint(x: plot.minX, y: pos))
            path.addLine(to: CGPoint(x: plot.maxX, y: pos))
            context.stroke(path, with: .color(.secondary.opacity(i == 0 ? 0.34 : 0.22)),
                           style: StrokeStyle(lineWidth: 0.8, dash: i == 0 ? [] : [4, 4]))
            let label = Text(metric.label(value)).font(.system(size: 11)).foregroundStyle(.secondary)
            context.draw(label, at: CGPoint(x: plot.minX - 8, y: pos), anchor: .trailing)
        }
        let gaps = min(rows.count - 1, max(1, Int(plot.width / 76)))
        for i in 0...gaps {
            let index = Int((Double(i * (rows.count - 1)) / Double(max(1, gaps))).rounded())
            let parts = rows[index].key.split(separator: "-").suffix(2).compactMap { Int($0) }
            let label = Text(parts.map(String.init).joined(separator: "/")).font(.system(size: 11)).foregroundStyle(.secondary)
            context.draw(label, at: CGPoint(x: x(index), y: plot.maxY + 18))
        }

        // The axes stay still. Columns unroll down from the real data points and
        // retain their full height while the spring settles across their width.
        let amount = min(1, max(0, mix))
        let gradient = Gradient(colors: [Color.cyan.mix(with: .blue, by: 0.52), .blue])
        var ink = context
        ink.translateBy(x: 0, y: plot.maxY * (1 - rise))
        ink.scaleBy(x: 1, y: rise)
        if amount > 0 {
            let width = min(54, step * 0.64) * (0.25 + 0.75 * mix)
            var columns = ink
            columns.opacity *= min(1, amount * 2)
            for i in rows.indices where values[i] != nil {
                let p = point(i)
                let rect = CGRect(x: p.x - width / 2, y: p.y, width: width, height: (plot.maxY - p.y) * amount)
                let fill = GraphicsContext.Shading.linearGradient(gradient, startPoint: p,
                    endPoint: CGPoint(x: p.x, y: max(p.y + 1, plot.maxY)))
                var column = columns
                column.opacity *= i == cursor || i == peak ? 1 : 0.75
                column.fill(Path(roundedRect: rect, cornerRadius: min(6, width / 2)), with: fill)
            }
        }
        if amount < 1 {
            var line = ink
            line.opacity *= 1 - amount
            // A missing cache rate has no point. Never connect across a day with no input.
            var group = [CGPoint]()
            for i in rows.indices {
                if values[i] != nil { group.append(point(i)) }
                else { drawSeries(group, in: &line); group.removeAll(keepingCapacity: true) }
            }
            drawSeries(group, in: &line)
        }

        if let best = values[peak], best > 0 {
            let p = point(peak)
            let label = Text(metric.label(best)).font(.system(size: 12, weight: .semibold)).foregroundStyle(.blue)
            let position = CGPoint(x: min(plot.maxX - 14, max(plot.minX + 18, p.x)), y: p.y - 13)
            // Never show a numeric label attached to an intermediate height.
            if abs(1 - rise) < 0.001 { context.draw(label, at: position) }
            if amount < 1 {
                ink.opacity *= 1 - amount
                dot(p, in: &ink)
            }
        }
        if let cursor, rows.indices.contains(cursor) {
            let p = point(cursor)
            var line = Path()
            line.move(to: CGPoint(x: p.x, y: plot.minY))
            line.addLine(to: CGPoint(x: p.x, y: plot.maxY))
            context.stroke(line, with: .color(.blue.opacity(0.66)), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            if values[cursor] != nil && abs(1 - rise) < 0.001 { dot(p, in: &context) }
        }
    }

    private func dot(_ p: CGPoint, in context: inout GraphicsContext) {
        let dot = Path(ellipseIn: CGRect(x: p.x - 4.5, y: p.y - 4.5, width: 9, height: 9))
        context.fill(dot, with: .color(.blue))
        context.stroke(dot, with: .color(Color(nsColor: .controlBackgroundColor)), lineWidth: 1.7)
    }

    private func drawSeries(_ points: [CGPoint], in context: inout GraphicsContext) {
        guard let first = points.first, let last = points.last else { return }
        var curve = Path()
        curve.move(to: first)
        // Harmonic tangents preserve local extrema and keep the line above the baseline.
        func slope(_ i: Int) -> CGFloat {
            guard i > 0, i + 1 < points.count else { return 0 }
            let a = points[i].y - points[i - 1].y
            let b = points[i + 1].y - points[i].y
            return a * b > 0 ? 2 * a * b / (a + b) : 0
        }
        for i in points.indices.dropFirst() {
            let p = points[i-1], q = points[i]
            curve.addCurve(to: q, control1: CGPoint(x: p.x + step / 3, y: p.y + slope(i-1) / 3),
                          control2: CGPoint(x: q.x - step / 3, y: q.y - slope(i) / 3))
        }
        var shade = curve
        shade.addLine(to: CGPoint(x: last.x, y: plot.maxY))
        shade.addLine(to: CGPoint(x: first.x, y: plot.maxY))
        shade.closeSubpath()
        let gradient = Gradient(colors: [Color.blue.opacity(0.27), .blue.opacity(0.035)])
        context.fill(shade, with: .linearGradient(gradient, startPoint: CGPoint(x: 0, y: plot.minY),
                                                  endPoint: CGPoint(x: 0, y: plot.maxY)))
        context.stroke(curve, with: .color(.blue), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        if rows.count <= 10 || points.count == 1 {
            for p in points { dot(p, in: &context) }
        }
    }
}

struct ModelsPanel: View {
    let models: [Bucket]
    let colors: [String: Color]
    @Binding var selected: String
    let reset: () -> Void
    @State private var hover: String?
    @Environment(\.accessibilityReduceMotion) private var reducedMotion

    private var total: Int { models.reduce(0) { $0 + $1.total } }
    private func percent(_ fraction: Double) -> String {
        if fraction > 0 && fraction < 0.001 { return "<0.1%" }
        return (100 * fraction).formatted(.number.precision(.fractionLength(1))) + "%"
    }

    private func pick(_ key: String) {
        hover = nil
        selected = selected == key ? "" : key
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("模型分布").font(.system(size: 17, weight: .semibold))
                Spacer()
                Text("按 Token 总量").font(.system(size: 12)).foregroundStyle(.secondary)
            }.frame(height: 36)
            if total > 0 {
                GeometryReader { bounds in
                    let size = bounds.size
                    let diameter = max(0, min(size.height, size.width * 0.43, size.width - 173))
                    let height = min(33, max(23, size.height / CGFloat(models.count)))
                    HStack(spacing: max(10, size.width * 0.045)) {
                        ring(diameter: diameter)
                        ScrollView(.vertical) {
                            VStack(spacing: 0) {
                                ForEach(models) { item in
                                    legend(item, height: height)
                                }
                            }
                        }
                        .scrollBounceBehavior(.basedOnSize)
                        .frame(height: min(size.height, height * CGFloat(models.count)))
                    }.frame(width: size.width, height: size.height)
                }
            } else {
                EmptyChart(reset: reset)
            }
        }
        .onChange(of: models.map(\.key)) { hover = nil }
    }

    private func legend(_ item: Bucket, height: CGFloat) -> some View {
        Button {
            pick(item.key)
        } label: {
            HStack(spacing: 6) {
                Circle().fill(colors[item.key] ?? .blue).frame(width: 9, height: 9)
                    .scaleEffect(hover == item.key && !reducedMotion ? 1.32 : 1)
                    .animation(reducedMotion ? nil : .spring(duration: 0.25, bounce: 0.36), value: hover == item.key)
                Text(item.key).font(.system(size: 12)).lineLimit(1).minimumScaleFactor(0.82)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(percent(Double(item.total) / Double(total))).font(.system(size: 12, weight: .semibold))
                    .monospacedDigit().fixedSize()
            }
            .padding(.horizontal, 4)
            .frame(height: height)
            .background(hover == item.key ? Color.primary.opacity(0.07) : .clear, in: .rect(cornerRadius: 7))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in
            if inside { hover = item.key }
            else if hover == item.key { hover = nil }
        }
        .help(details(item))
        .accessibilityHint(selected == item.key ? "取消该模型筛选" : "筛选该模型")
    }

    private func details(_ item: Bucket) -> String {
        item.key + " · " + item.total.formatted() + " Token · " + item.count.formatted() + " 个会话"
    }

    private struct Slice: Identifiable {
        let item: Bucket
        let start: Double
        let end: Double
        var id: String { item.key }
        var margin: Double { end - start == 1 ? 0 : min(0.0025, (end - start) * 0.08) }
    }

    private var slices: [Slice] {
        var offset = 0
        let sum = Double(total)
        return models.map { item in
            let prior = offset
            offset += item.total
            return Slice(item: item, start: Double(prior) / sum, end: Double(offset) / sum)
        }
    }

    private func ring(diameter: CGFloat) -> some View {
        let segments = slices
        let still = reducedMotion
        let active = segments.first { $0.id == hover }
        let center = diameter / 2
        func hit(_ point: CGPoint) -> String? {
            let u = point.x - center, v = point.y - center
            let radius = hypot(u, v)
            guard radius > center * 0.64, radius <= center else { return nil }
            let angle = Double(atan2(u, -v)) / (2 * Double.pi)
            let fraction = angle >= 0 ? angle : angle + 1
            return segments.first { $0.end > fraction }?.id
        }
        return ZStack {
            ForEach(segments) { s in
                Circle()
                    .trim(from: s.start + s.margin, to: s.end - s.margin)
                    .stroke(colors[s.id] ?? .blue, lineWidth: diameter * (hover == s.id ? 0.159 : 0.13))
                    .rotationEffect(.degrees(-90))
                    .padding(diameter * 0.086)
                    .opacity(active == nil || hover == s.id ? 1 : 0.38)
            }
            .animation(reducedMotion ? nil : .spring(duration: 0.31, bounce: 0.28), value: hover)
            .animation(reducedMotion ? nil : .smooth(duration: 0.32), value: selected)
            .keyframeAnimator(initialValue: CGFloat(1), trigger: reducedMotion ? "" : selected) { ring, width in
                // Stretch across the rim and recover the area on the perpendicular axis.
                let stretch = still ? 1 : width
                ring.scaleEffect(x: stretch, y: 1 / stretch)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(0.919, duration: 0.1)
                    CubicKeyframe(1.058, duration: 0.15)
                    CubicKeyframe(0.982, duration: 0.13)
                    CubicKeyframe(1, duration: 0.15)
                }
            }
            VStack(spacing: 3) {
                if let active {
                    Text(chartNumber(Double(active.item.total))).font(.system(size: 18, weight: .semibold))
                    Text(active.item.count.formatted() + " 个会话").font(.caption).foregroundStyle(.secondary)
                } else {
                    Text(models.count.formatted()).font(.system(size: min(33, diameter * 0.18), weight: .semibold))
                    Text("个模型").font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }
            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.68)
            .frame(width: diameter * 0.62)
        }
        .frame(width: diameter, height: diameter)
        .contentShape(Circle())
        .onContinuousHover { phase in
            switch phase {
            case .active(let point): hover = hit(point)
            case .ended: hover = nil
            }
        }
        .onTapGesture { point in if let key = hit(point) { pick(key) } }
        .help(active.map { details($0.item) } ?? "点击色块筛选模型")
        .accessibilityHidden(true)
    }
}
