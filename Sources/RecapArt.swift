import SwiftUI

/// All five illustrations are drawn in points, including their reflections. They
/// need no backdrop and render the same way when exported with ImageRenderer.
struct RecapArt: View {
    let page: Int
    let summary: Summary
    let accent: Color
    let highlight: Color

    private let center = CGPoint(x: 150, y: 140)
    private let ink = Color(red: 0.045, green: 0.033, blue: 0.23)
    private var palette: [Color] {
        [accent, highlight, Color(red: 0.43, green: 0.55, blue: 1),
         Color(red: 1, green: 0.50, blue: 0.72), .mint, .orange, .cyan, .purple]
    }

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 300, size.height / 280)
            guard scale > 0 else { return }
            context.translateBy(x: size.width / 2 - 150 * scale, y: size.height / 2 - 140 * scale)
            context.scaleBy(x: scale, y: scale)
            glow(&context, center, 139, accent.opacity(0.26))
            switch page {
            case 0: columns(&context)
            case 1: rhythm(&context)
            case 2: wheel(&context)
            case 3: ranking(&context)
            default: medal(&context)
            }
        }
        .accessibilityHidden(true)
    }

    private func disk(_ p: CGPoint, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
    }

    private func glow(_ g: inout GraphicsContext, _ p: CGPoint, _ radius: CGFloat, _ color: Color) {
        g.fill(disk(p, radius), with: .radialGradient(Gradient(colors: [color, color.opacity(0)]),
                                                     center: p, startRadius: 0, endRadius: radius))
    }

    private func pearl(_ g: inout GraphicsContext, _ p: CGPoint, _ r: CGFloat, _ color: Color) {
        let light = CGPoint(x: p.x - r * 0.35, y: p.y - r * 0.48)
        let colors = [Color.white, color.mix(with: .white, by: 0.46), color, color.mix(with: ink, by: 0.45), color]
        g.fill(disk(p, r), with: .radialGradient(Gradient(colors: colors), center: light,
                                                  startRadius: 0, endRadius: r * 1.6))
        g.stroke(disk(p, r), with: .color(.white.opacity(0.44)), lineWidth: 0.65)
    }

    private func glint(_ g: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
        let p = CGPoint(x: x, y: y)
        glow(&g, p, r * 2.4, .white.opacity(0.35))
        var star = Path()
        star.move(to: CGPoint(x: x, y: y - r))
        for end in [CGPoint(x: x + r * 0.78, y: y), CGPoint(x: x, y: y + r),
                    CGPoint(x: x - r * 0.78, y: y), CGPoint(x: x, y: y - r)] {
            star.addQuadCurve(to: end, control: p)
        }
        g.fill(star, with: .color(.white))
    }

    private func orbit(_ g: inout GraphicsContext, angle: Double) {
        var track = g
        track.translateBy(x: 150, y: 140)
        track.rotate(by: .degrees(angle))
        let path = Path(ellipseIn: CGRect(x: -143, y: -57, width: 286, height: 114))
        let ribbon = Gradient(colors: [accent, .white.opacity(0.13), highlight.opacity(0.04), .white.opacity(0.62)])
        track.stroke(path, with: .linearGradient(ribbon, startPoint: CGPoint(x: -128, y: -50),
                                                endPoint: CGPoint(x: 128, y: 50)), lineWidth: 1.15)
        pearl(&track, CGPoint(x: 0, y: -57), 4, highlight)
    }

    private func columns(_ g: inout GraphicsContext) {
        orbit(&g, angle: -27)
        orbit(&g, angle: 19)
        let hues = [Color(red: 0.45, green: 0.55, blue: 1), accent, highlight]
        for (i, hue) in hues.enumerated() {
            let x = CGFloat(82 + i * 68), y = CGFloat(144 - i * 51)
            let rect = CGRect(x: x - 26, y: y, width: 52, height: CGFloat(87 + i * 44))
            let body = Path(roundedRect: rect, cornerRadius: 26)
            let top = CGPoint(x: x, y: y)
            let bottom = CGPoint(x: x, y: rect.maxY)
            glow(&g, bottom, 46, hue.opacity(0.36))
            glow(&g, CGPoint(x: x, y: y + 26), 58, hue.opacity(0.34))
            let core = Gradient(colors: [hue.mix(with: .white, by: 0.58), hue, hue.mix(with: ink, by: 0.37), hue])
            g.fill(body, with: .linearGradient(core, startPoint: top, endPoint: bottom))
            let glass = Gradient(colors: [.white.opacity(0.64), .white.opacity(0.15), .white.opacity(0.03),
                                          ink.opacity(0.08), ink.opacity(0.25), .white.opacity(0.48)])
            g.fill(body, with: .linearGradient(glass, startPoint: CGPoint(x: rect.minX, y: y),
                                              endPoint: CGPoint(x: rect.maxX, y: y)))
            let lip = Gradient(colors: [.white, .white.opacity(0.18), .white.opacity(0.03), .white.opacity(0.80)])
            g.stroke(body, with: .linearGradient(lip, startPoint: top, endPoint: bottom), lineWidth: 1.45)
            var shine = Path()
            shine.addArc(center: CGPoint(x: x, y: y + 26), radius: 20, startAngle: .degrees(189),
                         endAngle: .degrees(260), clockwise: false)
            g.stroke(shine, with: .color(.white.opacity(0.83)), style: StrokeStyle(lineWidth: 4.4, lineCap: .round))
            var edge = Path()
            edge.addArc(center: CGPoint(x: x, y: rect.maxY - 26), radius: 20, startAngle: .degrees(24),
                        endAngle: .degrees(99), clockwise: false)
            g.stroke(edge, with: .color(.white.opacity(0.36)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
        glint(&g, 84, 75, 11)
        glint(&g, 98, 60, 4)
        glint(&g, 206, 48, 7)
        pearl(&g, CGPoint(x: 258, y: 179), 7, accent)
        pearl(&g, CGPoint(x: 42, y: 118), 5, highlight)
    }

    private func rhythm(_ g: inout GraphicsContext) {
        let days = summary.days
        if days.count <= 1 {
            orbit(&g, angle: -22)
            orbit(&g, angle: 29)
            if let day = days.first, day.total > 0 {
                glow(&g, center, 117, highlight.opacity(0.5))
                pearl(&g, center, 69, accent)
                glint(&g, 121, 89, 10)
            } else {
                g.stroke(disk(center, 64), with: .color(.white.opacity(0.28)), lineWidth: 2)
            }
            return
        }
        // One pearl per day for a full year. For longer custom intervals, fold
        // adjacent days into equally spaced bins without dropping the tail.
        let count = min(384, days.count)
        var bins = [Double](repeating: 0, count: count)
        for (i, day) in days.enumerated() { bins[i * count / days.count] += Double(day.total) }
        let columns = max(1, Int(ceil(sqrt(Double(count) * 1.5))))
        let rows = (count + columns - 1) / columns
        let spacing = min(68, 253 / CGFloat(columns), 188 / CGFloat(rows))
        let maximum = max(bins.max() ?? 0, 1)
        for (i, amount) in bins.enumerated() {
            let occupied = count <= 12 ? min(columns, count - (i / columns) * columns) : columns
            let u = CGFloat(i % columns) - CGFloat(occupied - 1) / 2
            let v = CGFloat(i / columns) - CGFloat(rows - 1) / 2
            let x = 150 + spacing * u
            let y = 140 + spacing * v - 11 * sin((x - 148) / 62)
            let p = CGPoint(x: x, y: y)
            if amount > 0 {
                let power = pow(amount / maximum, 0.34)
                let hue = accent.mix(with: highlight, by: power)
                let radius = spacing * (0.23 + 0.20 * power)
                glow(&g, p, spacing * 1.65, hue.opacity(0.12 + 0.34 * power))
                pearl(&g, p, radius, hue)
            } else {
                g.fill(disk(p, spacing * 0.19), with: .color(.white.opacity(0.18)))
            }
        }
        glint(&g, 249, 21, 7)
        glint(&g, 50, 252, 5)
    }

    private func wheel(_ g: inout GraphicsContext) {
        orbit(&g, angle: -34)
        let total = summary.models.reduce(0.0) { $0 + Double($1.total) }
        let colors = palette
        let track = disk(center, 88)
        g.stroke(track, with: .color(ink.opacity(0.52)), lineWidth: 44)
        var fraction = 0.0
        for (i, model) in summary.models.enumerated() where model.total > 0 && total > 0 {
            let next = fraction + Double(model.total) / total
            var arc = Path()
            arc.addArc(center: center, radius: 88, startAngle: .degrees(fraction * 360 - 90),
                       endAngle: .degrees(next * 360 - 90), clockwise: false)
            let hue = colors[i % colors.count]
            let glass = Gradient(colors: [hue.mix(with: .white, by: 0.65), hue, hue.mix(with: ink, by: 0.3),
                                          hue, hue.mix(with: .white, by: 0.75)])
            g.stroke(model.total == summary.total.total ? track : arc,
                     with: .radialGradient(glass, center: center, startRadius: 66, endRadius: 110),
                     lineWidth: 44)
            fraction = next
        }
        let sheen = Gradient(colors: [.white.opacity(0.65), .white.opacity(0), .white.opacity(0.28)])
        g.stroke(track, with: .linearGradient(sheen, startPoint: CGPoint(x: 62, y: 62),
                                             endPoint: CGPoint(x: 212, y: 194)), lineWidth: 44)
        g.stroke(disk(center, 116), with: .color(accent.opacity(0.4)), lineWidth: 0.9)
        g.stroke(disk(center, 60), with: .color(.white.opacity(0.27)), lineWidth: 0.9)
        let count = Text(String(summary.models.count)).font(.system(size: 48, weight: .bold, design: .rounded))
        g.draw(count.foregroundStyle(.white), at: CGPoint(x: 150, y: 128))
        let caption = Text(L("个模型", summary.models.count == 1 ? "model" : "models")).font(.system(size: 14, weight: .medium))
        g.draw(caption.foregroundStyle(.white.opacity(0.84)), at: CGPoint(x: 150, y: 166))
        glint(&g, 77, 59, 10)
        glint(&g, 243, 198, 6)
        pearl(&g, CGPoint(x: 33, y: 176), 7, highlight)
    }

    private func ranking(_ g: inout GraphicsContext) {
        let top = summary.projects.prefix(4)
        let total = summary.projects.reduce(0.0) { $0 + Double($1.total) }
        guard total > 0 else { return }
        let colors = palette
        for (i, project) in top.enumerated() {
            let y = 140 + 53 * (CGFloat(i) - CGFloat(top.count - 1) / 2)
            let fraction = Double(project.total) / total
            let hue = colors[i]
            let point = CGPoint(x: 31, y: y)
            glow(&g, point, 29, hue.opacity(0.30))
            g.fill(disk(point, 16), with: .color(hue.opacity(0.23)))
            g.stroke(disk(point, 16), with: .color(hue.opacity(0.75)), lineWidth: 1.2)
            let number = Text(String(i + 1)).font(.system(size: 16, weight: .bold, design: .rounded))
            g.draw(number.foregroundStyle(.white), at: point)
            let rect = CGRect(x: 60, y: y - 12, width: 153, height: 24)
            let slot = Path(roundedRect: rect, cornerRadius: 12)
            g.fill(slot, with: .color(.white.opacity(0.09)))
            g.stroke(slot, with: .color(.white.opacity(0.20)), lineWidth: 0.85)
            let width = rect.width * fraction
            let fill = Path(roundedRect: CGRect(x: rect.minX, y: rect.minY, width: width, height: rect.height),
                            cornerRadius: min(12, width / 2))
            let shine = Gradient(colors: [.white, hue, hue.mix(with: ink, by: 0.24), hue])
            g.fill(fill, with: .linearGradient(shine, startPoint: CGPoint(x: 60, y: y - 12),
                                               endPoint: CGPoint(x: 60, y: y + 12)))
            if width > 11 { glow(&g, CGPoint(x: 60 + width - 6, y: y), 22, hue.opacity(0.50)) }
            let value: String
            if fraction > 0 && fraction < 0.001 { value = "<0.1%" }
            else if fraction >= 0.9995 && fraction < 1 { value = ">99.9%" }
            else { value = String(format: "%.1f%%", 100 * fraction) }
            let share = Text(value).font(.system(size: 16, weight: .semibold, design: .rounded)).monospacedDigit()
            g.draw(share.foregroundStyle(.white), at: CGPoint(x: 286, y: y), anchor: .trailing)
        }
    }

    private func medal(_ g: inout GraphicsContext) {
        let p = CGPoint(x: 150, y: 124)
        let gold = Color(red: 1, green: 0.78, blue: 0.26)
        let light = CGPoint(x: 74, y: 41), shadow = CGPoint(x: 210, y: 200)
        for direction: CGFloat in [-1, 1] {
            var ribbon = Path()
            ribbon.move(to: CGPoint(x: 150, y: 183))
            for (x, y) in [(61, 160), (95, 247), (61, 240), (39, 267)] {
                ribbon.addLine(to: CGPoint(x: 150 + CGFloat(x) * direction, y: CGFloat(y)))
            }
            ribbon.closeSubpath()
            let colors = [ink, direction > 0 ? highlight : accent, .white.opacity(0.65)]
            let fill = Gradient(colors: colors)
            g.fill(ribbon, with: .linearGradient(fill, startPoint: CGPoint(x: 150, y: 193),
                                                 endPoint: CGPoint(x: 150, y: 267)))
            g.stroke(ribbon, with: .color(.white.opacity(0.47)), lineWidth: 1)
        }
        glow(&g, p, 123, highlight.opacity(0.56))
        let rim = Gradient(colors: [.white, accent, highlight, gold, .white])
        g.fill(disk(p, 99), with: .linearGradient(rim, startPoint: light, endPoint: shadow))
        for i in 0..<32 {
            let angle = Double(i) * .pi / 16
            var facet = Path()
            facet.move(to: p)
            facet.addArc(center: p, radius: 98, startAngle: .radians(angle),
                         endAngle: .radians(angle + .pi / 16), clockwise: false)
            facet.closeSubpath()
            g.fill(facet, with: .color(i.isMultiple(of: 2) ? .white.opacity(0.23) : ink.opacity(0.14)))
        }
        let enamel = Gradient(colors: [accent.mix(with: .white, by: 0.35), accent, ink, highlight])
        g.fill(disk(p, 83), with: .linearGradient(enamel, startPoint: light, endPoint: shadow))
        g.stroke(disk(p, 83), with: .color(.white.opacity(0.9)), lineWidth: 2.5)
        g.stroke(disk(p, 74), with: .color(.white.opacity(0.38)), lineWidth: 1)
        glow(&g, p, 71, gold.opacity(0.46))
        var star = g.resolve(Image(systemName: "star.fill"))
        star.shading = .linearGradient(Gradient(colors: [.white, .yellow, gold, .white]),
                                       startPoint: CGPoint(x: 124, y: 81), endPoint: CGPoint(x: 172, y: 170))
        g.draw(star, in: CGRect(x: 97, y: 70, width: 106, height: 101))
        glint(&g, 92, 45, 12)
        glint(&g, 247, 142, 9)
        glint(&g, 144, 82, 6)
        pearl(&g, CGPoint(x: 40, y: 157), 6, highlight)
        pearl(&g, CGPoint(x: 257, y: 70), 4, accent)
    }
}
