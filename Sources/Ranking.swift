import SwiftUI

private enum ProjectOrder {
    case total, fresh, output, rate, count

    var title: String {
        switch self {
        case .total: L("Token 总量", "Total tokens")
        case .fresh: L("未缓存输入", "Uncached input")
        case .output: L("输出 Token", "Output tokens")
        case .rate: L("缓存命中率", "Cache hit rate")
        case .count: L("会话数", "Sessions")
        }
    }

    func value(_ project: Bucket) -> Double {
        switch self {
        case .total: Double(project.total)
        case .fresh: Double(project.fresh)
        case .output: Double(project.output)
        case .rate: project.rate
        case .count: Double(project.count)
        }
    }
}

private struct RankedProject: Identifiable {
    let project: Bucket
    let rank: Int
    let label: String
    let share: Double
    var id: String { project.key }

    static func name(_ path: String) -> String {
        if path == "~" { return L("主目录", "Home") }
        return L10n.displayName(path).split(separator: "/").last.map(String.init) ?? path
    }
}

// Sorting is stable. Filtering and paging never change a project's rank or its
// fraction of usage in the dashboard's selected date/model/session scope.
private struct ProjectPage {
    let visible: ArraySlice<RankedProject>
    let count: Int
    let page: Int
    let pages: Int

    init(_ projects: [Bucket], matching search: String, page requested: Int,
         order: ProjectOrder, descending: Bool) {
        let term = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let total = projects.reduce(0) { $0 + $1.total }
        let labels = Dictionary(grouping: projects) { RankedProject.name($0.key) }
        let sorted = projects.sorted {
            let a = order.value($0), b = order.value($1)
            return descending ? a > b : a < b
        }
        let matches = sorted.enumerated().compactMap { index, project -> RankedProject? in
            let name = RankedProject.name(project.key)
            guard term.isEmpty || project.key.localizedCaseInsensitiveContains(term)
                || name.localizedCaseInsensitiveContains(term) else { return nil }
            let label = labels[name]?.count == 1 ? name : project.key
            let share = total > 0 ? Double(project.total) / Double(total) : 0
            return RankedProject(project: project, rank: index + 1, label: label, share: share)
        }
        let capacity = 8
        count = matches.count
        pages = max(1, (count + capacity - 1) / capacity)
        page = min(max(1, requested), pages)
        let start = (page - 1) * capacity
        visible = matches[start..<min(start + capacity, count)]
    }

    var pageButtons: [Int] {
        let lo = max(page - 2, 2), hi = min(page + 2, pages - 1)
        var numbers = [1]
        if lo > 2 { numbers.append(0) }
        if hi >= lo { numbers += lo...hi }
        if hi < pages - 1 { numbers.append(-1) }
        if pages > 1 { numbers.append(pages) }
        return numbers
    }
}

// Use the same column metrics for every row. The project name gets the
// remaining space, so very long paths cannot push the numeric columns aside.
private struct ProjectColumns {
    let rank, total, share, fresh, output, rate, count, arrow: CGFloat
    let compact: Bool

    init(_ width: CGFloat) {
        compact = width < 960
        rank = max(36, width * 0.05)
        total = max(92, width * 0.117)
        share = max(114, width * 0.179)
        fresh = max(L10n.isEnglish ? 104 : 94, width * 0.126)
        output = max(L10n.isEnglish ? 99 : 94, width * 0.118)
        rate = max(L10n.isEnglish ? 95 : 90, width * 0.107)
        count = max(L10n.isEnglish ? 70 : 64, width * 0.079)
        arrow = max(18, width * 0.024)
    }

    var shareInset: CGFloat { compact ? 14 : 30 }
}

struct RankingPanel: View {
    let projects: [Bucket]
    @Binding var search: String
    @Binding var page: Int
    let onSelect: (String) -> Void
    let reset: () -> Void

    @State private var order = ProjectOrder.total
    @State private var descending = true
    @FocusState private var searching: Bool

    var body: some View {
        let rows = ProjectPage(projects, matching: search, page: page, order: order, descending: descending)
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                Text(L("项目用量排行", "Project rankings")).font(.system(size: 17, weight: .semibold))
                Text(UsageText.number(rows.count))
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.blue)
                    .padding(.horizontal, 8).frame(height: 22)
                    .background(.blue.opacity(0.11), in: Capsule())
                Spacer()
                searchField
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)

            columnHeadings
            if rows.count == 0 {
                emptyResult
            } else {
                ForEach(rows.visible) { row in
                    ProjectLine(item: row) { onSelect(row.id) }
                    if row.id != rows.visible.last?.id || rows.pages > 1 {
                        Divider().padding(.horizontal, 20)
                    }
                }
            }
            if rows.pages > 1 { pagination(rows) }
        }
        .padding(.vertical, 14)
        .onChange(of: search) { page = 1 }
        .onChange(of: rows.pages) { page = rows.page }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(L("搜索项目或目录", "Search projects or folders"), text: $search)
                .textFieldStyle(.plain)
                .focused($searching)
                .accessibilityLabel(L("搜索项目或目录", "Search projects or folders"))
                .accessibilityIdentifier("ranking.search")
                .onExitCommand {
                    if search.isEmpty { searching = false } else { search = "" }
                }
            if !search.isEmpty {
                Button {
                    search = ""
                    searching = true
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("清空搜索", "Clear search"))
            }
        }
        .font(.system(size: 13))
        .padding(.horizontal, 13)
        .frame(width: 224, height: 34)
        .glassEffect(.regular, in: Capsule())
        .overlay {
            if searching { Capsule().strokeBorder(.tint, lineWidth: 1.5).allowsHitTesting(false) }
        }
    }

    private var columnHeadings: some View {
        GeometryReader { proxy in
            let c = ProjectColumns(proxy.size.width)
            HStack(spacing: 0) {
                Text(L("排名", "Rank")).frame(width: c.rank)
                Text(L("项目", "Project")).padding(.leading, 6).frame(maxWidth: .infinity, alignment: .leading)
                sortButton(.total).frame(width: c.total, alignment: .trailing)
                Text(L("用量占比", "Share of total")).padding(.leading, c.shareInset).frame(width: c.share, alignment: .leading)
                sortButton(.fresh).frame(width: c.fresh, alignment: .trailing)
                sortButton(.output).frame(width: c.output, alignment: .trailing)
                sortButton(.rate).frame(width: c.rate, alignment: .trailing)
                sortButton(.count).frame(width: c.count, alignment: .trailing)
                Color.clear.frame(width: c.arrow)
            }
            .font(.system(size: c.compact ? 11.5 : 12, weight: .medium))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .frame(height: 36)
        }
        .frame(height: 36)
        .padding(.horizontal, 20)
        .background(.primary.opacity(0.032))
    }

    private func sortButton(_ column: ProjectOrder) -> some View {
        let active = column == order
        let symbol = active ? (descending ? "arrow.down" : "arrow.up") : "chevron.up.chevron.down"
        return Button {
            descending = active ? !descending : true
            order = column
            page = 1
        } label: {
            HStack(spacing: 4) {
                Text(column.title).minimumScaleFactor(0.9)
                Image(systemName: symbol).font(.system(size: 9, weight: .semibold)).frame(width: 10)
            }
            .frame(height: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(active ? Color.blue : Color.secondary)
        .accessibilityLabel(column.title)
        .accessibilityValue(active ? (descending ? L("降序", "Descending") : L("升序", "Ascending")) : L("未排序", "Unsorted"))
        .help(active && descending
              ? L("按\(column.title)升序排列", "Sort by \(column.title.lowercased()), ascending")
              : L("按\(column.title)降序排列", "Sort by \(column.title.lowercased()), descending"))
    }

    private var emptyResult: some View {
        VStack(spacing: 10) {
            Text(search.isEmpty ? L("当前范围没有用量记录", "No usage for this selection") : L("没有匹配的项目", "No matching projects"))
                .foregroundStyle(.secondary)
            Button(search.isEmpty ? L("查看全部用量", "Show all usage") : L("清空搜索", "Clear search")) {
                page = 1
                if search.isEmpty {
                    order = .total
                    descending = true
                    reset()
                } else {
                    search = ""
                    searching = true
                }
            }
            .buttonStyle(.glass)
        }
        .frame(height: 108)
    }

    private func pagination(_ data: ProjectPage) -> some View {
        HStack(spacing: 4) {
            Text(L("共 \(data.count) 个项目", L10n.count(data.count, "project"))).foregroundStyle(.secondary)
            Spacer()
            Button { page = data.page - 1 } label: {
                Image(systemName: "chevron.left").frame(width: 28, height: 28)
            }
            .disabled(data.page == 1)
            .accessibilityLabel(L("上一页", "Previous page"))
            ForEach(data.pageButtons, id: \.self) { n in
                if n > 0 {
                    Button {
                        page = n
                    } label: {
                        Text(UsageText.number(n))
                            .fontWeight(n == data.page ? .semibold : .regular)
                            .foregroundStyle(n == data.page ? Color.blue : Color.primary)
                            .frame(minWidth: 28, minHeight: 28)
                            .background(.blue.opacity(n == data.page ? 0.12 : 0), in: Capsule())
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(L("第 \(n) 页", "Page \(n)"))
                    .accessibilityAddTraits(n == data.page ? .isSelected : [])
                } else {
                    Text("…").foregroundStyle(.secondary).frame(width: 20)
                }
            }
            Button { page = data.page + 1 } label: {
                Image(systemName: "chevron.right").frame(width: 28, height: 28)
            }
            .disabled(data.page == data.pages)
            .accessibilityLabel(L("下一页", "Next page"))
        }
        .buttonStyle(.plain)
        .font(.system(size: 12).monospacedDigit())
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }
}

private struct ProjectLine: View {
    let item: RankedProject
    let select: () -> Void
    @State private var hovered = false

    var body: some View {
        let project = item.project
        Button(action: select) {
            GeometryReader { proxy in
                let c = ProjectColumns(proxy.size.width)
                HStack(spacing: 0) {
                    rank.frame(width: c.rank)
                    name.padding(.leading, 6).frame(maxWidth: .infinity, alignment: .leading)
                    amount(project.total).fontWeight(.semibold).frame(width: c.total, alignment: .trailing)
                    share.padding(.leading, c.shareInset).frame(width: c.share)
                    amount(project.fresh).frame(width: c.fresh, alignment: .trailing)
                    amount(project.output).frame(width: c.output, alignment: .trailing)
                    Text(project.input > 0 ? percentage(project.rate, places: 2) : "—")
                        .frame(width: c.rate, alignment: .trailing)
                    Text(UsageText.number(project.count)).frame(width: c.count, alignment: .trailing)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(hovered ? Color.blue : Color.secondary.opacity(0.55))
                        .frame(width: c.arrow, alignment: .trailing)
                }
                .frame(height: 44)
                .font(.system(size: c.compact ? 12 : 13).monospacedDigit())
                .lineLimit(1)
            }
            .frame(height: 44)
            .padding(.horizontal, 20)
            .background(.blue.opacity(hovered ? 0.065 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(L("筛选项目 \(project.key)\n\(UsageText.number(project.total)) Token",
                "Filter by \(L10n.displayName(project.key))\n\(L10n.count(project.total, "token"))"))
        .accessibilityLabel(L("第 \(item.rank) 名，\(item.label)", "Rank \(item.rank), \(item.label)"))
        .accessibilityValue(accessibleUsage)
        .accessibilityHint(L("筛选此项目", "Filter by this project"))
    }

    private var accessibleUsage: String {
        let project = item.project
        let share = percentage(item.share * 100, places: 1)
        return L("总用量 \(UsageText.number(project.total)) Token，占比 \(share)，\(project.count) 个会话",
                 "\(L10n.count(project.total, "token")), \(share) of total, \(L10n.count(project.count, "session"))")
    }

    private var rank: some View {
        Text(UsageText.number(item.rank))
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(item.rank <= 3 ? Color.blue : Color.secondary)
            .frame(minWidth: 24, minHeight: 23)
            .background(.blue.opacity(item.rank <= 3 ? 0.1 : 0), in: RoundedRectangle(cornerRadius: 7))
    }

    private var name: some View {
        HStack(spacing: 8) {
            Image(systemName: "folder.fill")
                .foregroundStyle(.blue.gradient)
            Text(item.label)
                .fontWeight(.medium)
                .foregroundStyle(hovered ? Color.blue : Color.primary)
                .truncationMode(.middle)
        }
    }

    private var share: some View {
        HStack(spacing: 6) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(.primary.opacity(0.08))
                    Capsule().fill(.blue.gradient)
                        .frame(width: item.share > 0 ? max(2, proxy.size.width * item.share) : 0)
                }
            }
            .frame(height: 6)
            Text(percentage(item.share * 100, places: 1))
                .foregroundStyle(.secondary)
                .font(.system(size: 12).monospacedDigit())
                .frame(width: 53, alignment: .trailing)
        }
    }

    private func percentage(_ value: Double, places: Int) -> String {
        let minimum = places == 1 ? 0.1 : 0.01
        return (value > 0 && value < minimum ? "<" + String(minimum) : String(format: "%.*f", places, value)) + "%"
    }

    private func amount(_ value: Int) -> some View {
        Text(UsageText.compact(value)).minimumScaleFactor(0.85).help(UsageText.number(value))
    }
}
