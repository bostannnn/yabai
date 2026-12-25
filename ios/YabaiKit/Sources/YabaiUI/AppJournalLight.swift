import SwiftUI

extension EnvironmentValues {
    @Entry var journalPalette: LoopColors?
    package var journalColors: LoopColors { journalPalette ?? loopColors }
}

public struct AppJournalPanel<Content: View>: View {
    @Environment(\.loopColors) private var base
    let light: LoopLight.Panel
    let content: (LoopColors) -> Content

    public init(_ light: LoopLight.Panel, @ViewBuilder content: @escaping (LoopColors) -> Content) {
        self.light = light
        self.content = content
    }

    public var body: some View {
        let colors = light.colors(over: base)
        let shape = RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusContainer)
        VStack(alignment: .leading, spacing: .zero) { content(colors) }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(AppLayout.inset)
            .appContentColor(colors.onBackground)
            .environment(\.journalPalette, colors)
            .background {
                if base.highContrast { base.raised }
                else { AppJournalLight(light: light) }
            }
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(base.highContrast ? base.hair : LoopLight.Panel.ink.opacity(0.12),
                                   lineWidth: AppLayout.hairline).allowsHitTesting(false)
            }
    }
}

/// Only the background samples the clock. Offscreen panels have no timeline.
private struct AppJournalLight: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var scene
    @Environment(\.loopAmbientActive) private var active
    @State private var visible = false
    let light: LoopLight.Panel

    var body: some View {
        Group {
            if visible && scene == .active && active && !reduced {
                TimelineView(.animation(minimumInterval: 1.0 / 24)) { tick in
                    field(time: tick.date.timeIntervalSinceReferenceDate)
                }
            } else {
                field(time: 0)
            }
        }
        .onScrollVisibilityChange(threshold: 0.05) { visible = $0 }
        .onDisappear { visible = false }
        .accessibilityHidden(true).allowsHitTesting(false)
    }

    private func field(time: TimeInterval) -> some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            guard w > 0, h > 0 else { return }
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [light.ground, light.fade]), startPoint: .zero, endPoint: CGPoint(x: w, y: h)))
            func pool(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat,
                      _ color: Color, _ alpha: Double = LoopLight.Panel.shineAlpha) {
                var oval = context
                oval.translateBy(x: x * w, y: y * h)
                oval.scaleBy(x: rx * w, y: ry * h)
                oval.fill(Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)), with: .radialGradient(
                    Gradient(colors: [color.opacity(alpha), color.opacity(0)]),
                    center: .zero, startRadius: 0, endRadius: 1))
            }
            let drift = sin(time * .pi / 10)
            let glide = sin(time * .pi / 8)
            guard light == .time else {
                pool(0.87 + 0.08 * glide, 0.14, 0.97, 0.96, light.shine)
                pool(0.05 + 0.12 * drift, 1.04 - 0.06 * drift, 0.45, 0.36, light.shine)
                return
            }
            let sway = sin(time * .pi / 6)
            pool(0.42 + 0.1 * drift, 0.40, 0.52, 0.86, light.shine)
            pool(0.84 + 0.1 * sway, 0.06, 0.36, 0.62, LoopColors.rgb(0xFF7977), 0.26)
            pool(0.68 - 0.14 * glide, 1.02, 0.38, 0.56, LoopColors.rgb(0x31BCFF), 0.28)
            let thread = Gradient(stops: [
                .init(color: LoopColors.rgb(0xFF9BE8).opacity(0.34), location: 0),
                .init(color: light.shine.opacity(0.30), location: 0.45),
                .init(color: LoopColors.rgb(0x6FC8FF).opacity(0.16), location: 1)
            ])
            var lines = Path()
            for index in 0..<24 {
                let f = CGFloat(index) / 23
                lines.move(to: CGPoint(x: 0, y: h * (0.77 - 0.02 * f + 0.08 * glide)))
                lines.addCurve(to: CGPoint(x: w, y: h * (0.68 + 0.06 * f - 0.09 * glide)),
                    control1: CGPoint(x: w * (0.38 + 0.1 * sway), y: h * (0.23 + 0.29 * f + 0.13 * glide)),
                    control2: CGPoint(x: w * (0.58 + 0.1 * glide), y: h * (1.03 - 0.34 * f - 0.14 * sway)))
            }
            context.stroke(lines, with: .linearGradient(thread, startPoint: .zero,
                endPoint: CGPoint(x: w, y: 0)), lineWidth: AppLayout.hairline)
        }
    }
}
