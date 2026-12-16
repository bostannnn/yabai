import SwiftUI

public extension EnvironmentValues {
    @Entry var loopAmbientActive = true
    @Entry var loopReadingPane = false
}

public enum LoopReadingLayout {
    public static let headerRadius: CGFloat = 32
    public static let segmentInset: CGFloat = 3
    public static let segmentRadius = DesignTokens.Radius.radiusControl - segmentInset
    public static let title = DesignTokens.Typography.panelTitle.adjusted(size: 40, lineHeight: 41, weight: 850)
    public static let jacketWidth: CGFloat = 124
    public static let stripWidth: CGFloat = 128
    public static let smallWidth: CGFloat = 90
    public static let titleLines = 4
    public static func paneWidth(_ size: CGSize, largeType: Bool) -> CGFloat? {
        guard size.width >= 680, size.width > size.height else { return nil }
        // Keep the stacked jacket and large type in their own scrolling column.
        // Leave at least a full sheet's width for the catalog and its controls.
        if largeType { return size.width >= 1060 ? 480 : nil }
        return min(420, max(320, size.width * 0.35))
    }
}

public struct LoopShelfToggle: View {
    @Environment(\.loopColors) private var colors
    @Binding var hidden: Bool
    public init(hidden: Binding<Bool>) { _hidden = hidden }
    public var body: some View {
        AppTextButton(contentColor: colors.action, action: { hidden.toggle() }) {
            HStack(spacing: AppLayout.headingGap) {
                AppIcon(hidden ? .CollectionsBookmark : .VisibilityOff, size: AppLayout.fieldIcon)
                Text(hidden ? "Show shelves" : "Hide shelves")
            }.frame(minHeight: AppLayout.menuItemHeight)
        }
    }
}

/// Lightness stays bounded so dark ink remains readable at every point in the cycle.
public enum LoopLight {
    public static let controlHighlight = Color.white.opacity(0.21)
    public static let ink = Color(.sRGB, red: 0.075, green: 0.065, blue: 0.11)
    // Keep the jacket's actual dominant colors. The app accent is a fallback
    // only when there is no artwork, never a substitute for monochrome ink.
    static func tones(_ cover: AppCoverSwatches?, fallback: AppRGBA) -> [AppRGBA] {
        let main = Hsl.of(cover?.ambient ?? fallback.toArgb())
        let second = Hsl.of(cover?.ambientSecond ?? fallback.toArgb())
        func muted(_ value: Hsl) -> Bool { value.s * (1 - abs(2 * value.l - 1)) < 0.075 }
        func tone(_ h: Float, _ s: Float, _ l: Float) -> AppRGBA {
            var color = Hsl(h: h, s: s, l: l)
            while color.l < 0.96 && contrastRatio(color.toArgb(), Int32(bitPattern: 0xff13111c)) < 5.5 {
                color.l += 0.025
            }
            return AppRGBA(argb: color.toArgb())
        }
        if muted(main) && muted(second) {
            // Pale silver on black, deeper pewter on paper. Keep small foil
            // accents where the artwork has them, otherwise use warm ivory.
            let foil = cover?.accent.map(Hsl.of)
            return [tone(205, 0.10, main.l < 0.5 ? 0.81 : 0.64), tone(44, 0.24, 0.98),
                    tone(208, 0.13, 0.56), tone(foil?.h ?? 37, foil == nil ? 0.34 : 0.68, 0.80)]
        }
        let base = muted(main) ? second : main
        let accent = cover?.accent.map(Hsl.of)
        let other = !muted(second) && abs(second.h - base.h) > 10 ? second.h : accent?.h ?? base.h + 18
        let chroma = min(0.94, max(0.45, base.s))
        return [tone(base.h, chroma, 0.74), tone(other, chroma, 0.95),
                tone(base.h - 12, chroma, 0.59), tone(other + 9, chroma, 0.80)]
    }
}

public struct LoopAmbientField: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.loopColors) private var colors
    @Environment(\.scenePhase) private var scene
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.loopAmbientActive) private var active
    let cover: AppCoverSwatches?
    let visible: Bool
    public init(cover: AppCoverSwatches?, visible: Bool = true) {
        self.cover = cover
        self.visible = visible
    }
    static func canAnimate(visible: Bool, active: Bool, reduced: Bool, contrast: Bool) -> Bool {
        visible && active && !reduced && !contrast
    }
    public var body: some View {
        let tones = LoopLight.tones(cover, fallback: theme.colors.primary).map(\.color)
        (colors.highContrast ? colors.raised : tones[0]).overlay {
            if Self.canAnimate(visible: visible, active: active && scene == .active,
                               reduced: reduced, contrast: colors.highContrast) {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { frame in
                    field(tones, phase: frame.date.timeIntervalSinceReferenceDate * 0.94)
                }
            } else if !colors.highContrast { field(tones, phase: 0) }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
    private func field(_ tones: [Color], phase: Double) -> some View {
        let x = sin(phase), y = cos(phase)
        return Canvas { context, size in
            context.scaleBy(x: size.width, y: size.height)
            func pool(_ color: Color, _ dx: Double, _ dy: Double, _ radius: CGFloat) {
                context.fill(Path(CGRect(x: 0, y: 0, width: 1, height: 1)),
                    with: .radialGradient(Gradient(stops: [.init(color: color, location: 0), .init(color: color.opacity(0.82), location: 0.32), .init(color: color.opacity(0), location: 1)]),
                        center: CGPoint(x: 0.5 + dx, y: 0.5 + dy), startRadius: 0, endRadius: radius))
            }
            pool(tones[2], 0.43 * y, -0.38 * x, 0.73)
            pool(tones[3], -0.47 * y, 0.36 * x, 0.62)
            pool(tones[1], 0.44 * x, 0.35 * y, 0.53)
            // A broad reflected highlight moves across the field independently
            // of the pools. The cover, progress and type never move with it.
            let sweep = 0.5 + 0.64 * sin(phase * 0.63)
            let shine = tones[1].opacity(0.52)
            context.fill(Path(CGRect(x: 0, y: 0, width: 1, height: 1)),
                with: .linearGradient(Gradient(colors: [shine.opacity(0), shine, shine.opacity(0)]),
                    startPoint: CGPoint(x: sweep - 0.26, y: 0.40),
                    endPoint: CGPoint(x: sweep + 0.26, y: 0.60)))
        }
    }
}
