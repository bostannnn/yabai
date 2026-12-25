import SwiftUI

public extension EnvironmentValues {
    @Entry var loopAmbientActive = true
    @Entry var loopReadingPane = false
}

public enum LoopReadingLayout {
    public static let headerRadius: CGFloat = 34
    public static let segmentInset: CGFloat = 3
    public static let segmentRadius = DesignTokens.Radius.radiusControl - segmentInset
    public static let title = DesignTokens.Typography.panelTitle.adjusted(size: 40, lineHeight: 41, weight: 850)
    public static let gridByline = LoopType.body.adjusted(size: 13, lineHeight: 17, weight: 420)
    public static let resumeOverline = LoopType.caption.adjusted(size: 12.5, lineHeight: 17, weight: 750)
    public static let resumeAuthor = LoopType.body.adjusted(size: 15, lineHeight: 18, weight: 750)
    public static let resumePlace = resumeOverline.adjusted(weight: AppWeight.strong)
    public static let resumePercent = LoopType.caption.adjusted(lineHeight: 16, weight: AppWeight.heavy)
    public static let resumeTime = resumePlace.adjusted(lineHeight: 16, weight: 650)
    public static let titleAuthorGap: CGFloat = 10
    public static let authorPlaceGap: CGFloat = 12
    public static let jacketGap: CGFloat = 18
    public static let shelfGap: CGFloat = 14
    public static let catalogHeading = LoopType.section.adjusted(size: 22, lineHeight: 28)
    public static let shelfTitle = LoopType.title.adjusted(size: 18, lineHeight: 19, weight: 650)
    public static let singleShelf = LoopType.section.adjusted(size: 18, lineHeight: 22)
    public static let shelfTab = LoopType.caption.adjusted(size: 14, lineHeight: 19, weight: AppWeight.heading)
    public static let shelfCount = LoopType.caption.adjusted(weight: AppWeight.strong)
    public static let gridTitle = LoopType.body.adjusted(size: 14, lineHeight: 17, weight: 720)
    public static let largerGridTitle = gridTitle.adjusted(size: 17, lineHeight: 19)
    public static let shelfByline = LoopType.caption.adjusted(lineHeight: 17, weight: 450)
    public static let bookProgress = LoopType.caption.adjusted(size: 12, lineHeight: 15, weight: AppWeight.strong)
    public static let shelfColumnGap: CGFloat = 19
    public static let gridRowGap: CGFloat = 22
    public static let gridTrackHeight: CGFloat = 3
    public static let jacketWidth: CGFloat = 124
    public static let stripWidth: CGFloat = 135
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

/// Keep the source title and featured title on the same display scale.
/// Scale the line box and tracking with the face, including at accessibility sizes.
package struct LoopReadingTitle: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let source: Bool

    package init(source: Bool = false) {
        self.source = source
        _size = ScaledMetric(wrappedValue: source ? 23 : 42, relativeTo: source ? .headline : .largeTitle)
    }

    package func body(content: Content) -> some View {
        content.font(LoopReadingLayout.title.adjusted(size: size, weight: source ? AppWeight.heading : AppWeight.heavy).font)
            .tracking(-size * 0.05)
            .lineHeight(.exact(points: size * (source ? 1.2 : 1.02)))
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Fit the complete title into the two-line display area before falling back to truncation.
/// Larger Dynamic Type sizes use the reflowing title in the reading card.
package struct LoopPhoneReadingTitle: View {
    private let title: String
    package init(_ title: String) { self.title = title }

    private func candidate(_ size: CGFloat) -> some View {
        Text(title)
            .font(AppBookType.title(title, style: LoopReadingLayout.title.adjusted(size: size)).font)
            .lineHeight(.exact(points: size * 1.02))
            .fixedSize(horizontal: false, vertical: true)
    }

    package var body: some View {
        ViewThatFits(in: .vertical) {
            candidate(40)
            candidate(36)
            candidate(32)
            candidate(28)
            candidate(26)
            candidate(24)
            candidate(22)
            candidate(20)
            candidate(19).lineLimit(4)
        }
        .frame(height: LoopReadingLayout.title.lineHeight * 2, alignment: .topLeading)
    }
}

public struct LoopShelfToggle: View {
    @Environment(\.loopColors) private var colors
    @Binding var hidden: Bool
    public init(hidden: Binding<Bool>) { _hidden = hidden }
    public var body: some View {
        AppTextButton(contentColor: colors.action, action: { hidden.toggle() }) {
            HStack(spacing: AppLayout.headingGap) {
                AppIcon(hidden ? .ShowShelves : .HideShelves, size: AppLayout.fieldIcon)
                Text(hidden ? "Show shelves" : "Hide shelves")
            }.frame(minHeight: AppLayout.menuItemHeight)
        }
    }
}

/// Lightness stays bounded so dark ink remains readable at every point in the cycle.
public enum LoopLight {
    public static let controlHighlight = Color.white.opacity(0.21)
    public static let ink = Color(.sRGB, red: 0.0784, green: 0.0706, blue: 0.0745)
    // Keep the jacket's actual dominant colors. The app accent is a fallback
    // only when there is no artwork, never a substitute for monochrome ink.
    static func tones(_ cover: AppCoverSwatches?, fallback: AppRGBA) -> [AppRGBA] {
        let main = Hsl.of(cover?.ambient ?? fallback.toArgb())
        let second = Hsl.of(cover?.ambientSecond ?? fallback.toArgb())
        func muted(_ value: Hsl) -> Bool { value.s * (1 - abs(2 * value.l - 1)) < 0.075 }
        func tone(_ h: Float, _ s: Float, _ l: Float) -> AppRGBA {
            var color = Hsl(h: h, s: s, l: l)
            while color.l < 0.96 && contrastRatio(color.toArgb(), Int32(bitPattern: 0xff141213)) < 5.5 {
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
        // Loop light(): use the dominant hue and retain a distinct second ink
        // for the glow. Blue and magenta need extra lightness for dark text.
        let h = base.h
        let distance = abs(h - second.h)
        let glow = !muted(second) && min(distance, 360 - distance) > 10 ? second.h : h + 22
        let blue = h > 204 && h < 304
        let magenta = h >= 304 || h < 15
        return [tone(h, 0.95, blue ? 0.76 : magenta ? 0.72 : 0.64),
                tone(glow, 1, blue ? 0.88 : 0.82),
                tone(h - 19, 1, blue ? 0.70 : magenta ? 0.67 : 0.64),
                tone(h + 7, 1, blue ? 0.82 : 0.78)]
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
        ZStack {
            light(tones).id(cover).transition(.opacity)
        }.animation(reduced || colors.highContrast ? nil : AppMotion.effects, value: cover)
            .allowsHitTesting(false).accessibilityHidden(true)
    }
    private func light(_ tones: [Color]) -> some View {
        (colors.highContrast ? colors.raised : tones[0]).overlay {
            if Self.canAnimate(visible: visible, active: active && scene == .active,
                               reduced: reduced, contrast: colors.highContrast) {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { frame in
                    field(tones, phase: frame.date.timeIntervalSinceReferenceDate * 0.89)
                }
            } else if !colors.highContrast { field(tones, phase: 0) }
        }
    }
    private func field(_ tones: [Color], phase: Double) -> some View {
        let x = sin(phase), y = cos(phase)
        return Canvas { context, size in
            context.scaleBy(x: size.width, y: size.height)
            func pool(_ color: Color, _ dx: Double, _ dy: Double, _ radius: CGFloat) {
                context.fill(Path(CGRect(x: 0, y: 0, width: 1, height: 1)),
                    with: .radialGradient(Gradient(colors: [color, color.opacity(0)]),
                        center: CGPoint(x: 0.5 + dx, y: 0.5 + dy), startRadius: 0, endRadius: radius))
            }
            // Loop glow, heat and wash, in the same paint order as the reference.
            pool(tones[1], 0.36 * y, 0.34 * x, 0.49 * 1.55)
            pool(tones[2], 0.39 * x, -0.35 * y, 0.48 * 1.38)
            pool(tones[3], -0.39 * x, 0.33 * y, 0.45 * 1.23)
        }
    }
}
