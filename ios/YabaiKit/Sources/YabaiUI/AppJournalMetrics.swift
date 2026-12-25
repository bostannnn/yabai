import SwiftUI

public enum AppJournalTypography {
    public static let period = AppMaterialTypography.headlineMedium.adjusted(lineHeight: 34, weight: AppWeight.heavy)
    // The muted year is the medium run in the Compact period heading.
    private static let yearWeight = 500
    public static let year = period.adjusted(weight: yearWeight)
    public static let pageTitle = AppMaterialTypography.titleLarge.adjusted(lineHeight: 28, weight: AppWeight.heading)
    public static let label = AppMaterialTypography.titleMedium.adjusted(weight: AppWeight.heading)
    public static let figureLabel = label.adjusted(size: 17)
    public static let caption = AppMaterialTypography.labelMedium.adjusted(weight: AppWeight.strong)
    public static let tile = AppMaterialTypography.titleSmall.adjusted(weight: AppWeight.heading)
    public static let figure = digits(42)
    public static let rating = digits(52)
    private static func digits(_ size: CGFloat) -> AppTextStyle {
        AppTextStyle(size: size, lineHeight: size * 1.08, weight: AppWeight.heavy,
                     letterSpacingEm: -0.05, family: .sans, group: "Loop")
    }

    public static func total(_ text: String) -> AttributedString {
        let parts = text.split(separator: " ")
        let size: CGFloat = text.count > 12 ? 44 : parts.count <= 2 ? 64 : 46
        var result = AttributedString()
        for (index, part) in parts.enumerated() {
            let number = part.first?.isNumber == true
            let factor: CGFloat = index == 0 || (index == 1 && parts.count <= 2 && number) ? 1
                : number ? 0.62 : index == 1 ? 0.52 : 0.36
            let style = digits(size * factor).adjusted(weight: number ? AppWeight.heavy : AppWeight.heading)
            var run = AttributedString((number && index > 0 ? " " : "") + (index > 1 && part == "min" ? "m" : String(part)))
            run.font = style.font
            run.tracking = style.letterSpacing
            result += run
        }
        return result
    }
}

public enum AppJournalMetrics {
    public static let cover: CGFloat = 116
    // Fits “Lighthouse” at AX5 and leaves the next cover in view on a 375 pt phone.
    package static func coverWidth(for type: DynamicTypeSize) -> CGFloat {
        type.isAccessibilitySize ? 256 : cover
    }

    public static let single: CGFloat = 88
    public static let waiting: CGFloat = 32
    public static let overlap: CGFloat = 14
    public static let meterGap: CGFloat = 3
    public static let histogram: CGFloat = 124
    public static let hours: CGFloat = 96
    public static let curve: CGFloat = 84
}

public struct AppJournalReadPlaceholders: View {
    @Environment(\.journalColors) private var colors
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.scenePhase) private var scene
    @Environment(\.loopAmbientActive) private var active
    @State private var visible = false
    public init() {}
    public var body: some View {
        Group {
            if visible && scene == .active && active && !reduced {
                TimelineView(.animation(minimumInterval: 1.0 / 24)) { tick in
                    placeholders.opacity(Double(skeletonPulseAlpha(Int64(tick.date.timeIntervalSince1970 * 1000))))
                }
            } else {
                placeholders
            }
        }
        .onScrollVisibilityChange(threshold: 0.05) { visible = $0 }
        .onDisappear { visible = false }
        .accessibilityElement(children: .ignore).accessibilityLabel("Loading books")
    }

    private var placeholders: some View {
        let width = AppJournalMetrics.coverWidth(for: type)
        return HStack(spacing: AppLayout.gridGap) {
            ForEach(0..<4, id: \.self) { _ in
                VStack(alignment: .leading, spacing: AppLayout.headingGap) {
                    RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover).aspectRatio(2/3, contentMode: .fit)
                    RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover).frame(height: 20)
                    RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover).frame(width: width * 0.6, height: 16)
                }.frame(width: width)
            }
        }.foregroundStyle(colors.onBackground.opacity(0.16))
    }
}

public struct AppJournalWaitingHours: View {
    @Environment(\.journalColors) private var colors
    static let shares: [CGFloat] = [
        0.16, 0.08, 0.04, 0.04, 0.04, 0.04, 0.08, 0.2, 0.28, 0.16, 0.08, 0.08,
        0.2, 0.24, 0.12, 0.08, 0.12, 0.24, 0.36, 0.56, 0.8, 1, 0.72, 0.36,
    ]

    public init() {}

    public var body: some View {
        HStack(alignment: .bottom, spacing: AppLayout.headingGap / 2) {
            ForEach(Self.shares.indices, id: \.self) { hour in
                UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3)
                    .fill(colors.onBackground.opacity(0.16))
                    .frame(height: 88 * Self.shares[hour])
            }
        }.frame(maxWidth: AppEmptyStateDefaults.bodyMaxWidth).accessibilityHidden(true)
    }
}

package extension View {
    @ViewBuilder func journalText(_ style: AppTextStyle) -> some View {
        #if os(macOS)
        modifier(JournalPhoneText(style: style))
        #else
        loopText(style)
        #endif
    }
}

#if os(macOS)
/// The Mac host accepts DynamicTypeSize but keeps @ScaledMetric at 1. Use the
/// phone's body sizes when previewing accessibility layouts on the Mac.
private struct JournalPhoneText: ViewModifier {
    @Environment(\.dynamicTypeSize) private var size
    let style: AppTextStyle

    private var bodyPoints: CGFloat {
        switch size {
        case .accessibility1: 28
        case .accessibility2: 33
        case .accessibility3: 40
        case .accessibility4: 47
        case .accessibility5: 53
        default: 17
        }
    }

    func body(content: Content) -> some View {
        content.loopText(LoopType.scaled(style, by: bodyPoints / 17))
    }
}
#endif
