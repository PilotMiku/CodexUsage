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

private func periodLabel(_ summary: Summary) -> String {
    guard L10n.isEnglish else {
        return summary.from == summary.to ? summary.from : "\(summary.from) – \(summary.to)"
    }
    let end = Recap.dayLabel(summary.to, full: true)
    if summary.from == summary.to { return end }
    let start = Recap.dayLabel(summary.from, full: summary.from.prefix(4) != summary.to.prefix(4))
    return "\(start) – \(end)"
}

private func tokenLabel(_ value: Int) -> String {
    "\(UsageText.compact(value)) \(value == 1 ? "token" : "tokens")"
}

private struct RecapPage: View {
    let page: Int
    let report: Recap
    let year: Int?
    var summary: Summary { report.summary }
    var palette: RecapTheme { RecapTheme(page) }
    private var title: String {
        switch page {
        case 0:
            if let year { return L("这一年，你用了", "In \(year), you used") }
            return L("这段时间，你用了", "In this period, you used")
        case 1: return L("最长连续活跃", "Your longest streak")
        case 2: return L("用量最多的模型", "Your top model by tokens")
        case 3: return L("用量最多的项目", "Your top project by tokens")
        default: return year == nil ? L("你的使用风格", "Your usage style") : L("你的年度称号", "Your title for the year")
        }
    }
    private var fact: String {
        switch page {
        case 0: return UsageText.compact(summary.total.total)
        case 1: return L("\(report.longest) 天", L10n.count(report.longest, "day"))
        case 2: return summary.models.first.map { L10n.displayName($0.key) } ?? "—"
        case 3:
            guard let name = summary.projects.first?.key else { return "—" }
            if name == "~" { return L("主目录", "Home") }
            return L10n.displayName(name.split(separator: "/").last.map(String.init) ?? name)
        default: return report.persona
        }
    }
    private var caption: String {
        switch page {
        case 0:
            return L("\(summary.active) 个活跃日   ·   \(UsageText.number(summary.total.count)) 个会话",
                     "\(L10n.count(summary.active, "active day"))  ·  \(L10n.count(summary.total.count, "session"))")
        case 1:
            if report.longest <= 1 { return L("累计活跃 \(summary.active) 天", L10n.count(summary.active, "active day")) }
            let full = report.streakStart.prefix(4) != report.streakEnd.prefix(4)
            let start = Recap.dayLabel(report.streakStart, full: full)
            let end = Recap.dayLabel(report.streakEnd, full: full)
            return L("\(start) 至 \(end)", "\(start) – \(end)")
        case 2, 3:
            let share = Recap.rateLabel(page == 2 ? report.topModelShare : report.topProjectShare)
            return L("占总用量的 \(share)", "\(share) of all tokens")
        default:
            return L("\(summary.active) 天   ·   \(summary.projects.count) 个项目   ·   \(summary.models.count) 个模型",
                     "\(L10n.count(summary.active, "day"))  ·  \(L10n.count(summary.projects.count, "project"))  ·  \(L10n.count(summary.models.count, "model"))")
        }
    }
    private var paragraph: String {
        switch page {
        case 0:
            let first = Recap.dayLabel(report.firstDay, full: year == nil)
            let input = UsageText.compact(summary.total.input)
            let output = UsageText.compact(summary.total.output)
            return L("首个活跃日是 \(first)。输入共 \(input) 个 Token，输出共 \(output) 个 Token。",
                     "Your first active day was \(first). You used \(input) input \(summary.total.input == 1 ? "token" : "tokens") and \(output) output \(summary.total.output == 1 ? "token" : "tokens").")
        case 1:
            guard let peak = report.peak else { return "" }
            let date = Recap.dayLabel(peak.key, full: year == nil)
            let share = Recap.rateLabel(report.peakShare)
            return L("\(date) 是用量最高的一天。当天 \(peak.count) 个会话共用了 \(UsageText.compact(peak.total)) 个 Token，占这段时间的 \(share)。",
                     "\(date) was your busiest day. You used \(tokenLabel(peak.total)) across \(L10n.count(peak.count, "session")), accounting for \(share) of the total.")
        case 2:
            guard let model = summary.models.first else { return "" }
            let companion = summary.models.dropFirst().first.map {
                L("排在第二位的是 \($0.key)。", "\(L10n.displayName($0.key)) came in second.")
            } ?? L("这段记录中只出现了这一个模型。", "It was the only model in this period.")
            return L("它出现在 \(model.count) 个会话里，贡献了 \(UsageText.compact(model.total)) 个 Token。\(companion)",
                     "This model used \(tokenLabel(model.total)) across \(L10n.count(model.count, "session")). \(companion)")
        case 3:
            guard let project = summary.projects.first else { return "" }
            return L("这段时间，你在 \(summary.projects.count) 个项目里使用了 Codex。其中 \(project.count) 个会话来自这个项目，累计 \(UsageText.compact(project.total)) 个 Token。",
                     "You used Codex on \(L10n.count(summary.projects.count, "project")). This one accounted for \(tokenLabel(project.total)) across \(L10n.count(project.count, "session")).")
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
                        Text(L("Token", summary.total.total == 1 ? "token" : "tokens")).fixedSize().font(.system(size:21,weight:.semibold,design:.rounded)).foregroundStyle(palette.accent)
                    }
                }.frame(height: 62,alignment:.leading)
                Text(caption).font(.system(size: 16,weight:.semibold)).foregroundStyle(palette.accent)
                    .lineLimit(1).minimumScaleFactor(0.74)
                Text(paragraph).font(.system(size:15)).lineSpacing(5).foregroundStyle(.white.opacity(0.87))
                    .lineLimit(6).minimumScaleFactor(0.85).padding(.top,4).help(paragraph)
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
            Text(verbatim: year.map { L("Codex  ·  \(String($0)) 年度回顾", "Codex  ·  \(String($0)) Year in Review") }
                 ?? L("Codex  ·  用量回顾", "Codex  ·  Usage Recap"))
                .font(.system(size:20,weight:.semibold)).tracking(2)
            Text(L(summary.from == summary.to ? summary.from : "\(summary.from)  —  \(summary.to)", periodLabel(summary)))
                .font(.system(size:14,weight:.medium)).foregroundStyle(.white.opacity(0.68)).padding(.top, 10)
            Spacer()
            RecapArt(page:4,summary:summary,accent:gold.accent,highlight:gold.highlight)
                .frame(width:310,height:280)
            Text(report.persona).font(.system(size:52,weight:.heavy)).foregroundStyle(gold.accent)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(report.verdict.replacingOccurrences(of:"。", with:"。\n").trimmingCharacters(in:.newlines))
                .font(.system(size:18)).lineSpacing(7)
                .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                .padding(.top,18).padding(.horizontal,12)
            Spacer()
            HStack(spacing:0) {
                stat(L("Token 总量", "Total tokens"), UsageText.compact(summary.total.total))
                stat(L("活跃天数", "Active days"), String(summary.active))
                stat(L("会话数", "Sessions"), UsageText.number(summary.total.count))
                stat(L("项目数", "Projects"), String(summary.projects.count))
            }
            .padding(.vertical,23)
            .background(.white.opacity(0.09),in: RoundedRectangle(cornerRadius: 22))
            Text(L("按本机日志统计", "Based on logs from this Mac")).font(.system(size:13)).foregroundStyle(.white.opacity(0.6)).padding(.top,22)
        }
        .padding(40).frame(width:600,height:780)
        .foregroundStyle(.white).background(NightSky(theme:gold)).environment(\.colorScheme,.dark)
        .environment(\.locale, L10n.locale)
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
    private let sections = [L("总览","Overview"), L("节奏","Activity"), L("模型","Models"),
                            L("项目","Projects"), L("称号","Title")]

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
            Text(L("用量回顾", "Usage Recap")).font(.system(size:18,weight:.bold))
            Spacer()
            Menu {
                Picker(L("回顾范围", "Recap period"), selection: $year) {
                    ForEach(Recap.years(in:data),id:\.self) { number in
                        Text(verbatim: L(String(number) + " 年度", String(number))).tag(Optional(number))
                    }
                    Divider()
                    Text(L("当前筛选", "Current filters")).tag(Int?.none)
                }.pickerStyle(.inline)
            } label: {
                Text(verbatim: year.map { L("\(String($0)) 年度", String($0)) } ?? L("当前筛选", "Current filters")).fontWeight(.semibold)
            }.menuStyle(.button).buttonStyle(.glass).controlSize(.large)
                .help(L("年度包含全年本机记录，当前筛选沿用看板选项", "Choose a year for all local sessions or Current filters for the dashboard selection."))
            Button { dismiss() } label: {
                Image(systemName:"xmark").frame(width:34,height:34)
            }.buttonStyle(GelButtonStyle()).accessibilityLabel(L("关闭回顾", "Close recap")).keyboardShortcut(.cancelAction)
        }
    }

    private func save(_ report: Recap) {
        guard let data = RecapCard(report:report,year:year).png() else {
            errorMessage = L("暂时无法绘制总结卡，请重试。", "Couldn’t create the recap card. Please try again.")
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
                            .frame(width: i == page ? 61 : (L10n.isEnglish ? 54 : 44),height:4)
                        Text(sections[i]).font(.system(size:12,weight:.medium)).foregroundStyle(.white.opacity(i == page ? 1 : 0.68))
                    }.frame(height:40).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(i == page ? .isSelected : [])
            }
            Spacer()
            if page > 0 {
                Button { navigate(page-1) } label: {
                    Image(systemName:"chevron.left").frame(width:40,height:40)
                }.buttonStyle(GelButtonStyle()).accessibilityLabel(L("上一页", "Previous page"))
            }
            if page < 4 {
                Button { navigate(page+1) } label: {
                    HStack(spacing:8) {
                        Text(page == 3 ? L("揭晓称号", "Reveal Title") : L("下一页", "Next"))
                        Image(systemName:"arrow.right")
                    }.fontWeight(.semibold).frame(width:L10n.isEnglish ? 134 : 114,height:40)
                }.buttonStyle(GelButtonStyle(prominent:true,accent:.indigo))
            } else {
                Button { save(report) } label: {
                    Label(saved ? L("再次保存", "Save Again") : L("保存总结卡", "Save Card"),systemImage:saved ? "checkmark" : "square.and.arrow.down")
                        .fontWeight(.semibold).frame(width:139,height:40)
                }.buttonStyle(GelButtonStyle(prominent:true,accent:.indigo))
                    .help(L("导出 PNG，仅包含汇总数字和评语", "Save a PNG with summary stats and your title, without project or model names."))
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
                Text(periodLabel(s))
                Text("·")
                Text(year == nil ? L("沿用当前筛选", "Current filters") : L("全部本地会话", "All local sessions"))
            }.font(.system(size:12)).foregroundStyle(.white.opacity(0.7)).frame(maxWidth:.infinity,alignment:.leading).padding(.top,10)
            if s.total.total > 0 {
                ZStack {
                    RecapPage(page:page,report:report,year:year)
                        .id(page).transition(reduced ? .identity : motion)
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
                footer(report)
            } else {
                ContentUnavailableView(L("还没有用量记录", "No usage records"),systemImage:"calendar.badge.clock",
                                       description: Text(L("换一个年份或筛选范围试试。", "Try another year or change the dashboard filters.")))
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
                    Button(L("上一页", "Previous page")) { navigate(page-1) }.keyboardShortcut(.leftArrow,modifiers:[])
                    Button(L("下一页", "Next page")) { navigate(page+1) }.keyboardShortcut(.rightArrow,modifiers:[])
                }.opacity(0).accessibilityHidden(true)
            }
        }
        .fileExporter(isPresented:$exporting,document:file,contentType:.png,
                      defaultFilename:L("Codex-用量回顾-\(s.from)-\(s.to)", "Codex-Recap-\(s.from)-\(s.to)")) { result in
            switch result {
            case .success: saved = true
            case .failure(let error): errorMessage = error.localizedDescription
            }
            file = nil
        }
        .alert(L("总结卡保存失败", "Couldn’t save the recap card"), isPresented: Binding(get:{ !errorMessage.isEmpty },set:{ if !$0 { errorMessage = "" } })) {
            Button(L("好", "OK")) { errorMessage = "" }
        } message: { Text(errorMessage) }
    }
}
