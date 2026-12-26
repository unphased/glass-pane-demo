// Glass panes over a moving backdrop: Apple's Liquid Glass or a custom shader.
// Looking straight down. The slab grows a few points as it rises; text never scales.
import SwiftUI

enum Look: String, CaseIterable { case apple = "Liquid Glass", shader = "Corner shader" }

let gap: CGFloat = 8, radius: CGFloat = 14, rise: CGFloat = 3

/// One spring per pane, stepped once a frame.
@MainActor final class Lifts {
    var focus = 0, auto = true
    private var x = [CGFloat](repeating: 0, count: 4), v = [CGFloat](repeating: 0, count: 4)
    private var last: Double?, nextMove = 1.6, order = [1, 3, 2, 0], step = 0

    func at(_ t: Double) -> [CGFloat] {
        var dt = min(t - (last ?? t), 0.05); last = t
        if auto, t > nextMove { focus = order[step % 4]; step += 1; nextMove = t + 1.7 }
        while dt > 0 {
            let h = CGFloat(min(dt, 0.004)); dt -= 0.004
            for i in 0..<4 {
                // About 0.4 s with a small overshoot.
                v[i] += (((i == focus ? 1 : 0) - x[i]) * 230 - v[i] * 20) * h
                x[i] += v[i] * h
            }
        }
        return x
    }
}

func frames(in s: CGSize) -> [CGRect] {
    let w = s.width - gap * 2, h = s.height - gap * 2, l = (w * 0.5).rounded(), t = (h * 0.56).rounded()
    return [CGRect(x: gap, y: gap, width: l - gap / 2, height: t - gap / 2),
            CGRect(x: gap + l + gap / 2, y: gap, width: w - l - gap / 2, height: t - gap / 2),
            CGRect(x: gap, y: gap + t + gap / 2, width: l - gap / 2, height: h - t - gap / 2),
            CGRect(x: gap + l + gap / 2, y: gap + t + gap / 2, width: w - l - gap / 2, height: h - t - gap / 2)]
}

struct Stage: View {
    let look: Look, time: Double, lifts: [CGFloat]
    var onFocus: (Int) -> Void

    var body: some View {
        GeometryReader { geo in
            let rects = frames(in: geo.size)
            let slabs = zip(rects, lifts).map { $0.insetBy(dx: -rise * $1, dy: -rise * $1) }
            ZStack(alignment: .topLeading) {
                let water = Rectangle().fill(.black)
                    .colorEffect(ShaderLibrary.backdrop(.float2(geo.size), .float(time)))
                if look == .shader {
                    water.layerEffect(ShaderLibrary.glass(
                        .floatArray(zip(slabs, lifts).flatMap { [$0.minX, $0.minY, $0.width, $0.height, $1].map(Float.init) }),
                        .float(radius), .float(16)), maxSampleOffset: CGSize(width: 48, height: 48))
                } else {
                    water
                    ForEach(0..<4, id: \.self) { i in
                        AppleSlab(rect: slabs[i], lift: lifts[i], light: lightPoint(slabs))
                    }
                }
                ForEach(0..<4, id: \.self) { i in
                    // Laid out in the resting frame: no scaling, no reflow.
                    Text(samples[i]).font(.system(size: 10, weight: .medium, design: .monospaced)).lineSpacing(2)
                        .foregroundStyle(.white.opacity(0.82 + 0.18 * min(1, max(0, lifts[i]))))
                        .padding(14)
                        .frame(width: rects[i].width, height: rects[i].height, alignment: .topLeading).clipped()
                        .contentShape(Rectangle()).onTapGesture { onFocus(i) }
                        .offset(x: rects[i].minX, y: rects[i].minY)
                }
            }
        }
        .clipped()
    }

    private func lightPoint(_ slabs: [CGRect]) -> CGPoint {
        let i = lifts.indices.max { lifts[$0] < lifts[$1] } ?? 0
        return CGPoint(x: slabs[i].midX, y: slabs[i].midY)
    }
}

/// Apple's glass, with a layer shadow and a gradient rim for what its API can't set.
struct AppleSlab: View {
    let rect: CGRect, lift: CGFloat, light: CGPoint
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let l = min(1, max(0, lift))
        ZStack {
            // The even-odd mask keeps the shadow outside the glass.
            shape.fill(.black).shadow(color: .black.opacity(0.5 + 0.3 * l), radius: 4 + 14 * l, y: 2 + 10 * l)
                .mask { Ring(inner: shape).fill(style: FillStyle(eoFill: true)) }
            Color.clear.glassEffect(.clear.tint(.black.opacity(0.42 - 0.08 * l)), in: shape)
            shape.strokeBorder(RadialGradient(
                colors: [Color(red: 0.55, green: 0.87, blue: 1).opacity(0.95 * (1 - l)), .clear],
                center: UnitPoint(x: (light.x - rect.minX) / rect.width, y: (light.y - rect.minY) / rect.height),
                startRadius: 120, endRadius: 520), lineWidth: 1.5)
            shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.75 * l), .white.opacity(0.12 * l)],
                                              startPoint: .top, endPoint: .bottom), lineWidth: 1.2)
        }
        .frame(width: rect.width, height: rect.height).offset(x: rect.minX, y: rect.minY)
        .allowsHitTesting(false)
    }
}

struct Ring<S: Shape>: Shape {
    let inner: S
    func path(in r: CGRect) -> Path {
        var p = Path(r.insetBy(dx: -60, dy: -60)); p.addPath(inner.path(in: r)); return p
    }
}

struct Demo: View {
    @State private var lifts = Lifts()
    @State private var start = Date()
    /// "apple", "shader" or both side by side.
    @State private var only = Look.allCases.first { "\($0)" == UserDefaults.standard.string(forKey: "look") }

    var body: some View {
        TimelineView(.animation) { tl in
            let t = tl.date.timeIntervalSince(start), x = lifts.at(t)
            HStack(spacing: 2) {
                ForEach(only.map { [$0] } ?? Look.allCases, id: \.self) { look in
                    VStack(spacing: 0) {
                        Text(look.rawValue).font(.headline).foregroundStyle(.white).padding(.vertical, 8)
                        Stage(look: look, time: t, lifts: x) { lifts.auto = false; lifts.focus = $0 }
                    }
                }
            }
        }
        .background(.black)
        .focusable().focusEffectDisabled()
        .onKeyPress(characters: .init(charactersIn: "hjkl a123")) { press in
            switch press.characters {
            case "h": move(-1, 0)
            case "l": move(1, 0)
            case "k": move(0, -1)
            case "j": move(0, 1)
            case "1": only = .apple
            case "2": only = .shader
            case "3": only = nil
            default: lifts.auto.toggle()
            }
            return .handled
        }
    }
    private func move(_ dx: Int, _ dy: Int) {
        lifts.auto = false
        lifts.focus = min(1, max(0, lifts.focus % 2 + dx)) + 2 * min(1, max(0, lifts.focus / 2 + dy))
    }
}

@main struct GlassPaneDemo: App {
    var body: some Scene {
        WindowGroup {
            Demo()
            #if os(iOS)
                .statusBarHidden().persistentSystemOverlays(.hidden)
            #else
                .frame(minWidth: 900, minHeight: 560)
            #endif
        }
    }
}

let samples = [
    "~/rootshell main ❯ git log --oneline\nab2a740 Make pane swipes follow the finger\n4cf03b0 Switch tabs when Shift is held\n92effad Auto-hide the Rex server tab\nc3af4da Support Rex font size bindings\ncd4c768 Run bindings from the mouse wheel\nca7d9e7 Improve OpenSSH compatibility\n\n~/rootshell main ❯ swift test\nBuilding for debugging...\n[142/142] Linking tests\nTest Suite 'PaneTests' passed\n  38 tests, 0 failures (1.204 s)\n\n~/rootshell main ❯ ▊",
    "fn main() {\n    let panes = layout(size);\n    for pane in &panes {\n        let lift = spring(pane.focused);\n        draw_shadow(pane, lift);\n        draw_glass(pane, lift);\n        draw_text(pane); // never scaled\n    }\n}\n\n// straight down, no perspective\nfn slab(r: Rect, lift: f32) -> Rect {\n    r.outset(3.0 * lift)\n}\n\n NORMAL  glass.rs        12:1",
    "  PID  %CPU  MEM   COMMAND\n  501  12.4  310M  rootshell\n  733   3.1   88M  rootplex\n  912   1.8   54M  nvim\n 1044   0.6   21M  zsh\n 1187   0.2   12M  ssh\n\n load 1.42  1.18  0.97",
    "● Reading PaneSwipeController.swift\n● Found the sliding border\n\n  The border already moves between\n  panes during a swipe. Keyboard\n  focus can reuse it.\n\n> ▊",
]
