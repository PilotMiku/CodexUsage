import SwiftUI

/// Decorative color behind the native glass. The system supplies all optical effects.
struct RibbonBackground: View {
    let period: String
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var shift: CGFloat {
        switch period {
        case "1": return -0.052
        case "7": return -0.028
        case "month": return 0.026
        case "all": return 0.055
        case "custom": return 0.036
        default: return 0
        }
    }
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast
    private var dark: Bool { scheme == .dark }

    var body: some View {
        let drift = reduced ? CGFloat.zero : shift
        ZStack(alignment: .top) {
            Color(nsColor:.windowBackgroundColor)
            if !opaque && contrast != .increased {
                Canvas { context, size in
                    let w = size.width
                    let h = max(610, min(size.height, 900))
                    func p(_ x: CGFloat,_ y: CGFloat) -> CGPoint { CGPoint(x:w*x, y:h*y) }
                    func gradient(_ colors: [UInt], _ start: CGPoint, _ end: CGPoint) -> GraphicsContext.Shading {
                        let shades = colors.map { rgb in
                            Color(red:Double((rgb >> 16) & 255)/255,
                                  green:Double((rgb >> 8) & 255)/255, blue:Double(rgb & 255)/255)
                        }
                        return .linearGradient(Gradient(colors: shades),startPoint:start,endPoint:end)
                    }
                    let field = Path(CGRect(origin:.zero,size:size))
                    let sky = dark ? [0x09172d,0x163267,0x483f83] as [UInt] : [0xe7f6ff,0xb5d5ff,0xd7caff]
                    context.fill(field,with:gradient(sky,p(0,0),p(1,0.3)))
                    var blue = Path()
                    blue.move(to:p(-0.1,0.04))
                    blue.addCurve(to:p(0.55,0.18),control1:p(0.13,0.53), control2:p(0.29,-0.03))
                    blue.addCurve(to:p(1.04,0.04),control1:p(0.73,0.35), control2:p(0.83,0.30))
                    blue.addLine(to:p(1.1,1.1)); blue.addLine(to:p(-0.1,1.1)); blue.closeSubpath()
                    let sea: [UInt] = dark ? [0x1958a5,0x266497,0x1b3e76,0x5d4b9e,0x865489] : [0x8cc7ff,0x73dcfa,0x66a7fa,0xb39afd,0xffc3ec]
                    context.fill(blue,with:gradient(sea,p(0,0.3),p(1,0.15)))
                    var fold = Path()
                    fold.move(to:p(0.09,0.59))
                    fold.addCurve(to:p(1.1,-0.08),control1:p(0.55,0.50),control2:p(0.39,-0.18))
                    fold.addCurve(to:p(0.09,0.59),control1:p(0.6,-0.12),control2:p(0.71,0.54))
                    let glint: [UInt] = dark ? [0x355287,0x5664ae,0x355977,0x8377bd,0x413980] : [0x628bff,0xace5ff,0xf4fcff,0xb8bcff,0xd6a4fa]
                    context.fill(fold,with:gradient(glint,p(0.57,0.01),p(0.82,0.53)))
                    // Reflected light along the bend catches the glass as the period changes.
                    var fringe = Path()
                    fringe.move(to: p(0.04, 0.6))
                    fringe.addCurve(to: p(0.94, -0.09),control1: p(0.55,0.54),control2:p(0.36,-0.04))
                    fringe.addCurve(to: p(0.04, 0.6), control1: p(0.52,-0.06),control2:p(0.55,0.52))
                    let shades: [UInt] = dark ? [0x1689ed,0x3cbeff,0x787aff,0x4c50bc] : [0x73f6ff,0xd4fcff,0xb0f5ff,0xc7b9ff]
                    context.fill(fringe, with: gradient(shades,p(0.2,0.6),p(0.81,0.02)))
                    let seaLight = Gradient(colors: [Color.cyan.opacity(dark ? 0.26 : 0.48),.clear])
                    context.fill(field, with: .radialGradient(seaLight,center:p(0.28,0.28),startRadius:0,endRadius:0.24*w))
                    var crest = Path()
                    crest.move(to:p(-0.04,0.68))
                    crest.addCurve(to:p(0.46,0.31),control1:p(0.12,0.47),control2:p(0.18,0.1))
                    crest.addCurve(to:p(1.09,0.12),control1:p(0.69,0.5),control2:p(0.94,0.42))
                    crest.addLine(to:p(1.1,1.12)); crest.addLine(to:p(-0.1,1.12)); crest.closeSubpath()
                    let foam: [UInt] = dark ? [0x356283,0x3b549c,0x673b87] : [0xbbf8ff,0xa4c7ff,0xb4a9ff]
                    context.fill(crest,with:gradient(foam,p(0.1,0.36),p(0.9,0.59)))
                    let bottom = dark ? Color(red:0.055,green:0.075,blue:0.13) : Color(red:0.89,green:0.935,blue:0.985)
                    context.fill(field,with:.linearGradient(Gradient(colors:[bottom.opacity(0),bottom.opacity(0.82),bottom]),
                                startPoint:p(0,0.21),endPoint:p(0,0.84)))
                }
                .scaleEffect(x: 1.13, y: 1, anchor: .center)
                .visualEffect { content, geometry in
                    content.offset(x: geometry.size.width * drift)
                }
                .animation(reduced ? nil : .spring(duration: 0.86,bounce: 0.14),value: period)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

private struct SurfaceModifier<S: Shape>: ViewModifier {
    let shape: S
    let surface: DashboardGlass
    let interactive: Bool
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var scheme

    @ViewBuilder
    func body(content: Content) -> some View {
        if opaque || contrast == .increased {
            content.background(Color(nsColor:.controlBackgroundColor),in:shape)
                .overlay(shape.stroke(.primary.opacity(0.38),lineWidth:1))
        } else {
            let clear = surface == .liquid
            let backing = scheme == .dark ? Color.black : Color.white
            let opacity: Double = surface == .frosted ? 0.56 : clear ? 0.24 : 0
            content
                .background(backing.opacity(opacity),in:shape)
                .glassEffect((clear ? Glass.clear : Glass.regular).interactive(interactive),in:shape)
        }
    }
}

extension View {
    func opticalSurface<S: Shape>(_ surface: DashboardGlass, in shape: S, interactive: Bool = false) -> some View {
        modifier(SurfaceModifier(shape:shape, surface:surface, interactive:interactive))
    }
}

struct ContentPanel<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast
    @ViewBuilder let content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius:23,style:.continuous)
        let dark = scheme == .dark
        let base = dark ? Color(red:0.098,green:0.121,blue:0.177) : Color.white
        content
            .frame(maxWidth:.infinity)
            .background(base.opacity(opaque || contrast == .increased ? 1 : dark ? 0.95 : 0.91),in:shape)
            .overlay(shape.strokeBorder(contrast == .increased ? Color.primary : .white.opacity(dark ? 0.13:0.65),lineWidth:0.8))
            .shadow(color:Color.black.opacity(dark ? 0.07:0.035),radius:12,y:5)
    }
}

private struct MiniSeries: View {
    let values: [Double]
    let color: Color

    var body: some View {
        Canvas { context,size in
            let strideSize = max(1,Int(ceil(Double(values.count) / 36)))
            let samples = stride(from:0,to:values.count,by:strideSize).map {
                values[$0..<min(values.count,$0+strideSize)].max() ?? 0
            }
            guard samples.count>1, let top = samples.max(), let low = samples.min(), top > 0 else { return }
            let h = size.height-4
            var stroke = Path()
            var last = CGPoint.zero
            for (i,value) in samples.enumerated() {
                let x = size.width * CGFloat(i)/CGFloat(samples.count-1)
                let y = 2 + h * CGFloat((top-value)/max(0.001,top-low))
                let pt = CGPoint(x:x,y:y)
                if i == 0 { stroke.move(to:pt) }
                else {
                    let mid = (x + last.x)/2
                    stroke.addCurve(to:pt, control1:CGPoint(x:mid,y:last.y),control2:CGPoint(x:mid,y:y))
                }
                last = pt
            }
            var shade = stroke
            shade.addLine(to:CGPoint(x:size.width,y:size.height))
            shade.addLine(to:CGPoint(x:0,y:size.height))
            context.fill(shade,with:.linearGradient(Gradient(colors:[color.opacity(0.32),color.opacity(0)]),
                                                   startPoint:.zero,endPoint:CGPoint(x:0,y:size.height)))
            context.stroke(stroke,with:.color(color),style:StrokeStyle(lineWidth:1.6,lineCap:.round,lineJoin:.round))
        }.accessibilityHidden(true)
    }
}

// Only the reflection follows the pointer. Keep the refracting glass and the text
// in separate, stationary layers so neither is redrawn or tinted by a hover.
private struct MetricLight: View {
    let shape: RoundedRectangle
    @Environment(\.colorScheme) private var scheme
    @Environment(\.appearsActive) private var active
    @State private var point: CGPoint?

    var body: some View {
        GeometryReader { geometry in
            let bounds = CGRect(origin: .zero, size: geometry.size)
            ZStack {
                Color.clear
                if active, let point, bounds.width > 0, bounds.height > 0 {
                    let center = UnitPoint(x: point.x / bounds.width, y: point.y / bounds.height)
                    let white = Color.white
                    let strength: Double = scheme == .dark ? 0.19 : 0.42
                    let glow = RadialGradient(stops: [
                        .init(color: white.opacity(strength), location: 0),
                        .init(color: white.opacity(strength * 0.54), location: 0.28),
                        .init(color: white.opacity(strength * 0.13), location: 0.69),
                        .init(color: white.opacity(0), location: 1)
                    ], center: center, startRadius: 0, endRadius: 52)
                    let rim = RadialGradient(colors: [white, white.opacity(0.68), white.opacity(0)],
                                             center: center, startRadius: 0, endRadius: 104)
                    shape.fill(glow)
                        .overlay(shape.strokeBorder(rim, lineWidth: 1.65))
                        .allowsHitTesting(false)
                        .transition(.identity)
                }
            }
            .contentShape(shape)
            .onContinuousHover { phase in
                #if CHECK
                guard !NativeCheck.testingHover else { return }
                #endif
                track(phase, in: bounds)
            }
            #if CHECK
            .onReceive(NativeCheck.hoverPositions) { position in
                let frame = geometry.frame(in: .global)
                let local = CGPoint(x: position.x - frame.minX, y: position.y - frame.minY)
                track(frame.contains(position) ? .active(local) : .ended, in: bounds)
            }
            #endif
        }
        .onChange(of: active) { if !active { point = nil } }
        .onDisappear { point = nil }
        .transaction { $0.animation = nil; $0.disablesAnimations = true }
        .accessibilityHidden(true)
    }

    private func track(_ phase: HoverPhase, in bounds: CGRect) {
        switch phase {
        case .active(let location):
            point = active && shape.path(in: bounds).contains(location) ? location : nil
        case .ended:
            point = nil
        }
    }
}

private struct MetricTile: View {
    let title: String
    let symbol: String
    let color: Color
    let value: (String, String)
    let caption: String
    let detail: String
    let values: [Double]
    let compact: Bool
    let surface: DashboardGlass
    let query: UsageQuery
    let order: Int
    let magnitude: Double
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        VStack(alignment:.leading,spacing:6) {
            Label(title,systemImage:symbol)
                .labelStyle(StatLabelStyle(color:color))
            HStack(alignment:.firstTextBaseline,spacing:L10n.isEnglish ? 1 : 4) {
                Text(value.0).font(.system(size:compact ? 30:36,weight:.semibold)).monospacedDigit().tracking(-0.75)
                    .contentTransition(.numericText(value: magnitude))
                if !value.1.isEmpty {
                    Text(value.1).font(.system(size:compact ? 15:18,weight:.semibold))
                }
            }
            .lineLimit(1).minimumScaleFactor(0.78)
            .animation(reduced ? nil : .spring(duration:0.39, bounce:0.15), value:query)
            HStack(alignment:.center,spacing:6) {
                Text(caption).font(.system(size:compact ? 11:12)).foregroundStyle(.primary.opacity(0.82))
                    .lineLimit(1).minimumScaleFactor(0.9).layoutPriority(1)
                Spacer(minLength:0)
                if values.count > 1 {
                    MiniSeries(values:values,color:color)
                        .frame(minWidth:26,idealWidth:64,maxWidth:92).frame(height:24)
                }
            }
            .frame(height:23)
        }
        .padding(.horizontal,compact ? 15:20)
        .padding(.vertical,compact ? 13:16)
        .frame(maxWidth:.infinity,alignment:.leading)
        .allowsHitTesting(false)
        .background {
            Color.clear.opticalSurface(surface, in: shape).allowsHitTesting(false)
            if !reduced && !opaque && contrast != .increased {
                MetricLight(shape: shape)
            }
        }
        .contentShape(shape)
        .keyframeAnimator(initialValue: CGFloat.zero, trigger: reduced ? UsageQuery() : query) { view, bump in
            view.scaleEffect(x:1-bump*0.013,y:1+bump*0.034).offset(y:-4*bump)
        } keyframes: { _ in
            LinearKeyframe(0, duration:0.025 + Double(order) * 0.037)
            CubicKeyframe(-0.42, duration:0.07)
            CubicKeyframe(1, duration:0.13)
            CubicKeyframe(-0.31, duration:0.13)
            SpringKeyframe(0, duration:0.23, spring:.smooth)
        }
        .help(detail)
        .accessibilityElement(children:.combine)
        .accessibilityHint(detail)
    }
}

private struct StatLabelStyle: LabelStyle {
    let color: Color
    func makeBody(configuration:Configuration) -> some View {
        HStack(spacing:7) {
            configuration.icon.foregroundStyle(color).font(.system(size:15,weight:.semibold)).frame(width:17)
            configuration.title.font(.system(size:13,weight:.medium))
        }
    }
}

struct Metrics: View {
    let summary: Summary
    let query: UsageQuery
    let surface: DashboardGlass
    let compact: Bool
    let gap: CGFloat
    var body: some View {
        let t = summary.total
        let days = query.day.isEmpty ? summary.days : []
        let daily = Int((Double(t.total)/Double(max(days.count,1))).rounded())
        let rate = t.input > 0 ? (String(format:"%.2f",t.rate),"%") : ("—","")
        let activity = L("活跃 \(summary.active) 天 · \(summary.projects.count) 个项目",
                         L10n.count(summary.active, "day") + " · " + L10n.count(summary.projects.count, "project"))
        let columns = Array(repeating:GridItem(.flexible(minimum:0),spacing:gap),count:4)
        LazyVGrid(columns:columns,spacing:0) {
            MetricTile(title:L("Token 总量", "Total Tokens"),symbol:"square.3.layers.3d",color:.blue,value:UsageText.split(t.total),
                       caption:L("日均 \(UsageText.compact(daily))", "\(UsageText.compact(daily)) per day"),
                       detail:L("输入 \(UsageText.number(t.input))，输出 \(UsageText.number(t.output))", "\(UsageText.number(t.input)) input tokens and \(UsageText.number(t.output)) output tokens"),
                       values:days.map{Double($0.total)},compact:compact,surface:surface,
                       query:query,order:0,magnitude:Double(t.total))
            MetricTile(title:L("输出 Token", "Output Tokens"),symbol:"arrow.up.forward.square",color:.teal,value:UsageText.split(t.output),
                       caption:L("其中推理 \(UsageText.compact(t.reasoning))", "\(UsageText.compact(t.reasoning)) reasoning"),
                       detail:L("输出 \(UsageText.number(t.output))，其中推理 \(UsageText.number(t.reasoning))", "\(UsageText.number(t.output)) output tokens, including \(UsageText.number(t.reasoning)) reasoning tokens"),
                       values:days.map{Double($0.output)},compact:compact,surface:surface,
                       query:query,order:1,magnitude:Double(t.output))
            MetricTile(title:L("缓存命中率", "Cache Hit Rate"),symbol:"cylinder.split.1x2",color:.purple,value:rate,
                       caption:L("缓存输入 \(UsageText.compact(t.cached))", "\(UsageText.compact(t.cached)) cached"),
                       detail:L("缓存输入 \(UsageText.number(t.cached))，总输入 \(UsageText.number(t.input))", "\(UsageText.number(t.cached)) of \(UsageText.number(t.input)) input tokens were cached"),
                       values:days.filter{$0.input>0}.map(\.rate),compact:compact,surface:surface,
                       query:query,order:2,magnitude:t.rate)
            MetricTile(title:L("活跃会话", "Active Sessions"),symbol:"bubble.left.and.bubble.right",color:.orange,value:(UsageText.number(t.count),L("个", "")),
                       caption:activity,
                       detail:L("当前范围内有用量的会话数，跨天只计一次。", "Each session with usage in this range counts once, even if it spans multiple days."),
                       values:days.map{Double($0.count)},compact:compact,surface:surface,
                       query:query,order:3,magnitude:Double(t.count))
        }
    }
}
