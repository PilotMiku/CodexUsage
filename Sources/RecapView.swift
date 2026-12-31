import AppKit
import SwiftUI
import UniformTypeIdentifiers

private struct RecapTheme {
    let accent: Color
    let highlight: Color
    let base: Color
    init(_ page: Int) {
        let sky = Color(red: 0.33, green: 0.84, blue: 1)
        let teal = Color(red: 0.27, green: 1, blue: 0.8)
        let lilac = Color(red: 0.77, green: 0.66, blue: 1)
        let pink = Color(red: 1, green: 0.56, blue: 0.79)
        let gold = Color(red: 1, green: 0.80, blue: 0.39)
        switch page {
        case 0: (accent, highlight, base) = (sky, teal, Color(red: 0.11, green: 0.16, blue: 0.58))
        case 1: (accent, highlight, base) = (teal, sky, Color(red: 0.025, green: 0.29, blue: 0.36))
        case 2: (accent, highlight, base) = (lilac, sky, Color(red: 0.24, green: 0.09, blue: 0.55))
        case 3: (accent, highlight, base) = (pink, lilac, Color(red: 0.38, green: 0.085, blue: 0.37))
        default: (accent, highlight, base) = (gold, pink, Color(red: 0.33, green: 0.12, blue: 0.49))
        }
    }
}

private struct NightSky: View {
    let theme: RecapTheme
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red:0.037,green:0.055,blue:0.17),theme.base],
                           startPoint:.bottomLeading,endPoint:.topTrailing)
            RadialGradient(colors:[theme.accent.opacity(0.2),.clear],
                           center:UnitPoint(x:0.79,y:0.43),startRadius:0,endRadius:270)
            RadialGradient(colors:[theme.highlight.opacity(0.15),.clear],
                           center:UnitPoint(x:0.22,y:1.08),startRadius:0,endRadius:225)
            Canvas { g, size in
                for n in 1...75 {
                    let x = CGFloat(n * 217 % 359) / 359 * size.width
                    let y = CGFloat(n * n * 187 % 433) / 433 * size.height
                    let d: CGFloat = n.isMultiple(of: 7) ? 2.3 : 1.25
                    g.fill(Path(ellipseIn: CGRect(x:x,y:y,width:d,height:d)),
                           with:.color(.white.opacity(n.isMultiple(of: 7) ? 0.47 : 0.2)))
                }
            }
        }.accessibilityHidden(true)
    }
}

private func dayLabel(_ day: String, full: Bool = false) -> String {
    let parts = day.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3 else { return day }
    return (full ? "\(parts[0]) 年 " : "") + "\(parts[1]) 月 \(parts[2]) 日"
}

private func rateLabel(_ rate: Double) -> String {
    if rate > 0 && rate < 0.1 { return "不足 0.1%" }
    if rate > 99.95 && rate < 100 { return "超过 99.9%" }
    return rate.formatted(.number.precision(.fractionLength(0...1))) + "%"
}

private struct RecapPage: View {
    let page: Int
    let report: Recap
    let year: Int?
    var summary: Summary { report.summary }
    var palette: RecapTheme { RecapTheme(page) }
    private var title: String {
        switch page {
        case 0: return year == nil ? "这段时间，你用了" : "这一年，你用了"
        case 1: return "最长连续活跃"
        case 2: return "用量最多的模型"
        case 3: return "用量最多的项目"
        default: return year == nil ? "你的使用风格" : "你的年度称号"
        }
    }
    private var fact: String {
        switch page {
        case 0: return UsageText.compact(summary.total.total)
        case 1: return "\(report.longest) 天"
        case 2: return summary.models.first?.key ?? "—"
        case 3:
            guard let name = summary.projects.first?.key else { return "—" }
            if name == "~" { return "主目录" }
            return name.split(separator: "/").last.map(String.init) ?? name
        default: return report.persona
        }
    }
    private var caption: String {
        switch page {
        case 0: return "\(summary.active) 个活跃日   ·   \(UsageText.number(summary.total.count)) 个会话"
        case 1:
            if report.longest <= 1 { return "累计活跃 \(summary.active) 天" }
            let full = report.streakStart.prefix(4) != report.streakEnd.prefix(4)
            return "\(dayLabel(report.streakStart, full: full)) 至 \(dayLabel(report.streakEnd, full: full))"
        case 2: return "占总用量的 \(rateLabel(report.topModelShare))"
        case 3: return "占总用量的 \(rateLabel(report.topProjectShare))"
        default: return "\(summary.active) 天   ·   \(summary.projects.count) 个项目   ·   \(summary.models.count) 个模型"
        }
    }
    private var paragraph: String {
        switch page {
        case 0:
            let first = dayLabel(report.firstDay, full: year == nil)
            return "首个活跃日是 \(first)。输入共 \(UsageText.compact(summary.total.input)) 个 Token，输出共 \(UsageText.compact(summary.total.output)) 个 Token。"
        case 1:
            guard let peak = report.peak else { return "" }
            let date = dayLabel(peak.key, full: year == nil)
            return "\(date) 是用量最高的一天。当天 \(peak.count) 个会话共用了 \(UsageText.compact(peak.total)) 个 Token，占这段时间的 \(rateLabel(report.peakShare))。"
        case 2:
            guard let model = summary.models.first else { return "" }
            let companion = summary.models.dropFirst().first.map { "排在第二位的是 \($0.key)。" } ?? "这段记录中只出现了这一个模型。"
            return "它出现在 \(model.count) 个会话里，贡献了 \(UsageText.compact(model.total)) 个 Token。" + companion
        case 3:
            guard let project = summary.projects.first else { return "" }
            return "这段时间，你在 \(summary.projects.count) 个项目里使用了 Codex。其中 \(project.count) 个会话来自这个项目，累计 \(UsageText.compact(project.total)) 个 Token。"
        default: return report.verdict
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment:.leading,spacing: 14) {
                Text(title).font(.system(size: 19,weight: .medium))
                HStack(alignment:.firstTextBaseline,spacing:8) {
                    Text(fact)
                        .font(.system(size: page == 0 || page == 1 ? 55 : 43,weight:.bold,design:.rounded))
                        .lineLimit(1).minimumScaleFactor(0.46).truncationMode(.middle)
                        .foregroundStyle(LinearGradient(colors:[.white, palette.accent],startPoint:.top,endPoint:.bottomTrailing))
                        .help(fact)
                    if page == 0 {
                        Text("Token").font(.system(size:21,weight:.semibold,design:.rounded)).foregroundStyle(palette.accent)
                    }
                }.frame(height: 62,alignment:.leading)
                Text(caption).font(.system(size: 16,weight:.semibold)).foregroundStyle(palette.accent)
                    .lineLimit(1).minimumScaleFactor(0.74)
                Text(paragraph).font(.system(size:15)).lineSpacing(5).foregroundStyle(.white.opacity(0.87))
                    .fixedSize(horizontal:false, vertical:true).padding(.top,4)
            }.frame(width:342,alignment:.leading)
            RecapArt(page:page,summary:summary,accent:palette.accent,highlight:palette.highlight)
                .frame(width:300,height:280)
        }
    }
}

private struct RecapPNG: FileDocument {
    static let readableContentTypes: [UTType] = [.png]
    let bytes: Data
    init(_ bytes: Data) { self.bytes = bytes }
    init(configuration: ReadConfiguration) throws { bytes = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: bytes) }
}

/// An export contains only aggregate counts and the local verdict, never paths, names or text from logs.
struct RecapCard: View {
    let report: Recap
    let year: Int?
    private let gold = RecapTheme(4)

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 9) {
            Text(value).font(.system(size:25,weight:.bold,design:.rounded)).lineLimit(1).minimumScaleFactor(0.6)
            Text(title).font(.system(size:15)).foregroundStyle(.white.opacity(0.76))
        }.frame(maxWidth:.infinity)
    }
    var body: some View {
        let summary = report.summary
        VStack(spacing: 0) {
            Text(verbatim: year.map { "Codex  ·  \(String($0)) 年度回顾" } ?? "Codex  ·  用量回顾")
                .font(.system(size:20,weight:.semibold)).tracking(2)
            Text(summary.from == summary.to ? summary.from : "\(summary.from)  —  \(summary.to)")
                .font(.system(size:14,weight:.medium)).foregroundStyle(.white.opacity(0.68)).padding(.top, 10)
            Spacer()
            RecapArt(page:4,summary:summary,accent:gold.accent,highlight:gold.highlight)
                .frame(width:310,height:280)
            Text(report.persona).font(.system(size:52,weight:.heavy)).foregroundStyle(gold.accent)
            Text(report.verdict.replacingOccurrences(of:"。", with:"。\n").trimmingCharacters(in:.newlines))
                .font(.system(size:18)).lineSpacing(7)
                .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                .padding(.top,18).padding(.horizontal,12)
            Spacer()
            HStack(spacing:0) {
                stat("Token 总量", UsageText.compact(summary.total.total))
                stat("活跃天数", String(summary.active))
                stat("会话数", UsageText.number(summary.total.count))
                stat("项目数", String(summary.projects.count))
            }
            .padding(.vertical,23)
            .background(.white.opacity(0.09),in: RoundedRectangle(cornerRadius: 22))
            Text("按本机日志统计").font(.system(size:13)).foregroundStyle(.white.opacity(0.6)).padding(.top,22)
        }
        .padding(40).frame(width:600,height:780)
        .foregroundStyle(.white).background(NightSky(theme:gold)).environment(\.colorScheme,.dark)
    }

    @MainActor func png() -> Data? {
        let renderer = ImageRenderer(content:self)
        renderer.scale = 2
        guard let image = renderer.cgImage else { return nil }
        return NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])
    }
}

struct RecapView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var data: Snapshot
    @State private var query: UsageQuery
    @State private var year: Int?
    @State private var page = 0
    @State private var forward = true
    @State private var file: RecapPNG?
    @State private var exporting = false
    @State private var errorMessage = ""
    @State private var saved = false
    private let sections = ["总览","节奏","模型","项目","称号"]

    init(data: Snapshot, query: UsageQuery) {
        _data = State(initialValue:data)
        _query = State(initialValue:query)
        _year = State(initialValue:Recap.years(in:data).first)
        #if CHECK
        if ProcessInfo.processInfo.environment["CODEX_USAGE_SCOPE"] == "selected" {
            _year = State(initialValue:nil)
        }
        if let raw = ProcessInfo.processInfo.environment["CODEX_USAGE_PAGE"], let number = Int(raw) {
            _page = State(initialValue:min(4,max(0,number)))
        }
        #endif
    }

    private func navigate(_ index: Int) {
        guard (0..<sections.count).contains(index), page != index else { return }
        forward = index > page
        withAnimation(reduced ? .none : .spring(duration:0.51,bounce:0.23)) { page = index }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:36,height:36)
            Text("用量回顾").font(.system(size:18,weight:.bold))
            Spacer()
            Menu {
                Picker("回顾范围", selection: $year) {
                    ForEach(Recap.years(in:data),id:\.self) { number in
                        Text(verbatim: String(number) + " 年度").tag(Optional(number))
                    }
                    Divider()
                    Text("当前筛选").tag(Int?.none)
                }.pickerStyle(.inline)
            } label: {
                Text(verbatim: year.map { "\(String($0)) 年度" } ?? "当前筛选").fontWeight(.semibold)
            }.menuStyle(.button).buttonStyle(.glass).controlSize(.large)
                .help("年度包含全年本机记录，当前筛选沿用看板选项")
            Button { dismiss() } label: {
                Image(systemName:"xmark").frame(width:34,height:34)
            }.buttonStyle(GelButtonStyle()).accessibilityLabel("关闭回顾").keyboardShortcut(.cancelAction)
        }
    }

    private func save(_ report: Recap) {
        guard let data = RecapCard(report:report,year:year).png() else {
            errorMessage = "暂时无法绘制总结卡，请重试。"
            return
        }
        file = RecapPNG(data)
        exporting = true
    }

    private func footer(_ report: Recap) -> some View {
        HStack(spacing: 8) {
            ForEach(sections.indices, id:\.self) { i in
                Button { navigate(i) } label: {
                    VStack(spacing:7) {
                        Capsule().fill(i == page ? RecapTheme(page).accent : Color.white.opacity(i < page ? 0.7 : 0.18))
                            .frame(width: i == page ? 61 : 44,height:4)
                        Text(sections[i]).font(.system(size:12,weight:.medium)).foregroundStyle(.white.opacity(i == page ? 1 : 0.68))
                    }.frame(height:40).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(i == page ? .isSelected : [])
            }
            Spacer()
            if page > 0 {
                Button { navigate(page-1) } label: {
                    Image(systemName:"chevron.left").frame(width:40,height:40)
                }.buttonStyle(GelButtonStyle()).accessibilityLabel("上一页")
            }
            if page < 4 {
                Button { navigate(page+1) } label: {
                    HStack(spacing:8) {
                        Text(page == 3 ? "揭晓称号" : "下一页")
                        Image(systemName:"arrow.right")
                    }.fontWeight(.semibold).frame(width:114,height:40)
                }.buttonStyle(GelButtonStyle(prominent:true,accent:.indigo))
            } else {
                Button { save(report) } label: {
                    Label(saved ? "再次保存" : "保存总结卡",systemImage:saved ? "checkmark" : "square.and.arrow.down")
                        .fontWeight(.semibold).frame(width:139,height:40)
                }.buttonStyle(GelButtonStyle(prominent:true,accent:.indigo))
                    .help("导出 PNG，仅包含汇总数字和评语")
            }
        }
    }

    var body: some View {
        let report = Recap(data, year:year, query:query)
        let s = report.summary
        let motion = AnyTransition.scale(scale:0.90).combined(with:.opacity)
            .combined(with:.offset(x:forward ? 48 : -48))
        VStack(spacing: 0) {
            header
            HStack(spacing:7) {
                Text(s.from == s.to ? s.from : "\(s.from) – \(s.to)")
                Text("·")
                Text(year == nil ? "沿用当前筛选" : "全部本地会话")
            }.font(.system(size:12)).foregroundStyle(.white.opacity(0.7)).frame(maxWidth:.infinity,alignment:.leading).padding(.top,10)
            if s.total.total > 0 {
                ZStack {
                    RecapPage(page:page,report:report,year:year)
                        .id(page).transition(reduced ? .identity : motion)
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
                footer(report)
            } else {
                ContentUnavailableView("还没有用量记录",systemImage:"calendar.badge.clock",
                                       description: Text("换一个年份或筛选范围试试。"))
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
            }
        }
        .padding(.horizontal,32).padding(.vertical,22)
        .frame(width:736,height:466)
        .foregroundStyle(.white)
        .background(NightSky(theme:RecapTheme(page)))
        .environment(\.colorScheme,.dark)
        .onChange(of:page) {
            #if CHECK
            print("Recap opened page", page)
            #endif
        }
        .onChange(of:year) { page = 0; saved = false }
        .background {
            if s.total.total > 0 {
                HStack {
                    Button("上一页") { navigate(page-1) }.keyboardShortcut(.leftArrow,modifiers:[])
                    Button("下一页") { navigate(page+1) }.keyboardShortcut(.rightArrow,modifiers:[])
                }.opacity(0).accessibilityHidden(true)
            }
        }
        .fileExporter(isPresented:$exporting,document:file,contentType:.png,
                      defaultFilename:"Codex-用量回顾-\(s.from)-\(s.to)") { result in
            switch result {
            case .success: saved = true
            case .failure(let error): errorMessage = error.localizedDescription
            }
            file = nil
        }
        .alert("总结卡保存失败", isPresented: Binding(get:{ !errorMessage.isEmpty },set:{ if !$0 { errorMessage = "" } })) {
            Button("好") { errorMessage = "" }
        } message: { Text(errorMessage) }
    }
}
