import SwiftUI

struct GelChoice: Identifiable {
    let id: String
    let title: String
    let width: CGFloat
    let symbol: String?
    init(_ id: String, _ title: String, _ width: CGFloat, _ symbol: String? = nil) {
        self.id = id
        self.title = title
        self.width = width
        self.symbol = symbol
    }
}

private struct Deformation {
    var width: CGFloat = 1
    var height: CGFloat = 1
}

private struct GelLens: View {
    let width: CGFloat
    let held: Bool
    let pulse: Int
    let surface: DashboardGlass
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let dark = scheme == .dark
        let solid = opaque || contrast == .increased
        let fill = dark ? Color(red: 0.08, green: 0.35, blue: 0.73) : Color(red: 0.38, green: 0.78, blue: 1)
        let shape = Capsule()
        shape.fill(fill.opacity(solid ? 1 : dark ? 0.73 : 0.55))
            .background {
                if !solid {
                    Color.clear.glassEffect(surface == .frosted ? .regular : .clear, in: shape)
                }
            }
            .overlay {
                if !solid {
                    shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.94),.white.opacity(0.08),
                        .blue.opacity(0.22),.white.opacity(0.76)], startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1.15)
                }
            }
            .frame(width: width, height: 32)
            .shadow(color: .blue.opacity(held ? 0.26 : 0.14), radius: held ? 8 : 4, y: 2)
            .scaleEffect(x: held && !reduced ? 1.12 : 1, y: held && !reduced ? 1.36 : 1)
            .animation(reduced ? nil : .spring(duration: 0.25, bounce: 0.30), value: held)
            .keyframeAnimator(initialValue: Deformation(), trigger: reduced ? 0 : pulse) { view, amount in
                view.scaleEffect(x: amount.width, y: amount.height)
            } keyframes: { _ in
                KeyframeTrack(\.width) {
                    CubicKeyframe(1.23, duration: 0.13)
                    CubicKeyframe(1.08, duration: 0.09)
                    CubicKeyframe(0.94, duration: 0.105)
                    CubicKeyframe(1.035, duration: 0.11)
                    SpringKeyframe(1, duration: 0.15, spring: .smooth)
                }
                KeyframeTrack(\.height) {
                    CubicKeyframe(0.96, duration: 0.045)
                    CubicKeyframe(1.36, duration: 0.15)
                    CubicKeyframe(1.19, duration: 0.12)
                    CubicKeyframe(0.93, duration: 0.14)
                    SpringKeyframe(1, duration: 0.15, spring: .smooth)
                }
            }
            .allowsHitTesting(false)
    }
}

/// A native, single-focus control. Only a release or keyboard action changes the filter.
struct GelSegments: View {
    let label: String
    let choices: [GelChoice]
    let value: String
    let surface: DashboardGlass
    var compact = false
    let select: (String) -> Void
    @GestureState private var touch: DragGesture.Value?
    @State private var pulse = 0
    @FocusState private var focused: Bool
    @State private var hover: Int?
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.isEnabled) private var enabled

    private var index: Int? { choices.firstIndex { $0.id == value } }
    private func center(_ i: Int) -> CGFloat {
        4 + choices.prefix(i).reduce(0) { $0 + $1.width } + choices[i].width / 2
    }
    private func nearest(_ x: CGFloat) -> Int {
        choices.indices.min { abs(center($0) - x) < abs(center($1) - x) } ?? 0
    }
    private var dragging: Bool { abs(touch?.translation.width ?? 0) >= 3 }
    private var held: Bool {
        guard let touch else { return false }
        return dragging || nearest(touch.startLocation.x) == index
    }
    private func commit(_ i: Int, animate: Bool) {
        guard enabled, choices.indices.contains(i) else { return }
        if animate { pulse &+= 1 }
        if i != index { select(choices[i].id) }
    }

    var body: some View {
        let length = choices.reduce(CGFloat(8)) { $0 + $1.width }
        let current = dragging ? nearest(touch?.location.x ?? 0) : index
        let snap: Animation? = reduced ? nil : dragging ? .smooth(duration: 0.085) : .spring(duration: 0.48, bounce: 0.23)
        ZStack(alignment: .leading) {
            Color.clear.opticalSurface(surface, in: Capsule())
            if let current {
                let x = dragging ? min(center(choices.count-1), max(center(0), touch?.location.x ?? 0)) : center(current)
                GelLens(width: choices[current].width, held: held, pulse: pulse, surface: surface)
                    .position(x: x, y: 20)
                    .animation(snap, value: x)
                    .animation(snap, value: current)
            }
            HStack(spacing: 0) {
                ForEach(choices.indices, id: \.self) { i in
                    let item = choices[i]
                    let active = i == current
                    Group {
                        if let symbol = item.symbol {
                            Image(systemName: symbol).font(.system(size: 15, weight: .medium))
                        } else {
                            Text(item.title).font(.system(size: compact ? 12 : 13, weight: active ? .semibold : .medium))
                        }
                    }
                    .lineLimit(1).fixedSize()
                    .scaleEffect(!reduced && active && held ? 1.10 : 1)
                    .animation(reduced ? nil : .bouncy(duration: 0.23), value: held)
                    .frame(width: item.width, height: 32)
                    .background(.primary.opacity(hover == i && !active && !held ? 0.07 : 0), in: Capsule())
                    .accessibilityLabel(item.title)
                    .accessibilityAddTraits(active ? [.isButton,.isSelected] : [.isButton])
                    .accessibilityAction { commit(i, animate: true) }
                }
            }.padding(.horizontal,4)
        }
        .frame(width: length, height: 40)
        .contentShape(Capsule())
        .onContinuousHover { phase in
            switch phase {
            case .active(let pt): hover = nearest(pt.x)
            case .ended: hover = nil
            }
        }
        .gesture(DragGesture(minimumDistance: 0)
            .updating($touch) { state, live, _ in live = state }
            .onEnded { event in
                guard event.location.y > -24, event.location.y < 64 else { return }
                let i = nearest(event.location.x)
                commit(i, animate: abs(event.translation.width) < 3 && i != index)
            })
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .overlay {
            if focused {
                Capsule().strokeBorder(.blue.opacity(0.75),lineWidth:1.4)
                    .padding(-2).allowsHitTesting(false)
            }
        }
        .onKeyPress(keys: [.leftArrow, .rightArrow]) { key in
            let delta = key.key == .rightArrow ? 1 : -1
            commit(((index ?? 0) + delta + choices.count) % choices.count, animate: true)
            return .handled
        }
        .accessibilityElement(children: .contain).accessibilityLabel(label)
    }
}

struct GelButtonStyle: ButtonStyle {
    var prominent = false
    var accent: Color = .blue
    var grouped = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let shape = Capsule()
        return configuration.label
            .foregroundStyle(prominent ? Color.white : Color.primary)
            .contentShape(shape)
            .background {
                if grouped {
                    shape.fill(.primary.opacity(pressed ? 0.12 : 0))
                } else if prominent {
                    Color.clear.glassEffect(.regular.tint(accent).interactive(), in: shape)
                } else {
                    Color.clear.glassEffect(.regular.interactive(), in: shape)
                }
            }
            .opacity(enabled ? 1 : 0.43)
            .scaleEffect(x: !reduced && pressed ? 0.91 : 1, y: !reduced && pressed ? 1.075 : 1)
            .animation(reduced ? nil : .spring(duration: pressed ? 0.15 : 0.4, bounce: pressed ? 0.12 : 0.49), value: pressed)
    }
}
