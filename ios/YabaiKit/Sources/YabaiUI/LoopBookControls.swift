import SwiftUI

public enum LoopType {
    public static let title = book(size: 40, height: 40, weight: 550)
    public static let wideTitle = book(size: 50, height: 50, weight: 550)
    public static let synopsis = book(size: 20, height: 27, weight: 450)
    public static let section = DesignTokens.Typography.panelTitle.adjusted(size: 20, lineHeight: 26, weight: 790)
    public static let caption = DesignTokens.Typography.labelMedium.adjusted(size: 13, lineHeight: 18, weight: AppWeight.heading)
    public static let body = DesignTokens.Typography.bodyMedium.adjusted(size: 16, lineHeight: 22, weight: 520)
    public static let action = body.adjusted(weight: AppWeight.heavy)
    public static let sourceTitle = section.adjusted(size: 46, lineHeight: 50, weight: AppWeight.heavy)
    public static let sourceDescription = body.adjusted(size: 14, lineHeight: 20)
    public static let connectionTitle = section.adjusted(size: 40, lineHeight: 42, weight: AppWeight.heavy)
    public static let readerTitle = synopsis.adjusted(size: 18, lineHeight: 21)
    public static let chapterTitle = synopsis.adjusted(size: 18, lineHeight: 22)
    public static let openingTitle = title.adjusted(size: 22, lineHeight: 28)
    public static let compactTitle = title.adjusted(size: 26, lineHeight: 30)
    public static let journalTitle = title.adjusted(size: 26, lineHeight: 28)
    public static func scaled(_ style: AppTextStyle, by scale: CGFloat) -> AppTextStyle {
        style.adjusted(size: style.size * scale, lineHeight: style.lineHeight * scale)
    }
    private static func book(size: CGFloat, height: CGFloat, weight: Int) -> AppTextStyle {
        AppTextStyle(size: size, lineHeight: height, weight: weight, letterSpacingEm: size > 20 ? -0.025 : 0,
                     family: .book, group: "Loop")
    }
}

private struct LoopText: ViewModifier {
    let style: AppTextStyle
    let naturalHeight: Bool
    #if os(macOS)
    @Environment(\.phonePreviewScale) private var scale
    #else
    @ScaledMetric private var scale: CGFloat
    #endif
    init(style: AppTextStyle, naturalHeight: Bool, relativeTo: Font.TextStyle) {
        self.style = style
        self.naturalHeight = naturalHeight
        #if !os(macOS)
        _scale = ScaledMetric(wrappedValue: 1, relativeTo: relativeTo)
        #endif
    }
    func body(content: Content) -> some View {
        let scaled = LoopType.scaled(style, by: scale)
        Group {
            if naturalHeight {
                content.font(scaled.font).tracking(scaled.letterSpacing)
            } else {
                // This style already includes Dynamic Type, even inside an appDynamicType container.
                content.appTextStyle(scaled).environment(\.appTypeScale, 1)
            }
        }.fixedSize(horizontal: false, vertical: true)
    }
}

public extension View {
    func loopText(_ style: AppTextStyle, naturalHeight: Bool = false, relativeTo: Font.TextStyle = .body) -> some View {
        modifier(LoopText(style: style, naturalHeight: naturalHeight, relativeTo: relativeTo))
    }
}

/// Measure the full byline and title with the space left by the jacket. No second-frame resize.
private struct JacketLayout: Layout {
    let largeText: Bool
    private func metrics(_ proposal: ProposedViewSize, _ views: Subviews) -> (CGFloat, CGSize, CGSize, Bool) {
        let width = proposal.width ?? 350
        let stack = largeText || width < 310
        let jacket = CGSize(width: width * 0.4, height: width * 0.6)
        let text = views[1].sizeThatFits(.init(width: stack ? width : width - jacket.width - 21, height: nil))
        return (width, jacket, text, stack)
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let (width, jacket, text, stack) = metrics(proposal, subviews)
        return CGSize(width: width, height: stack ? jacket.height + 16 + text.height : max(jacket.height, text.height))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (_, jacket, text, stack) = metrics(.init(bounds.size), subviews)
        subviews[0].place(at: CGPoint(x: bounds.minX, y: stack ? bounds.minY : bounds.midY - jacket.height / 2),
                          proposal: .init(jacket))
        subviews[1].place(at: CGPoint(x: stack ? bounds.minX : bounds.minX + jacket.width + 21,
                                      y: stack ? bounds.minY + jacket.height + 16 : bounds.midY - text.height / 2),
                          proposal: .init(text))
    }
}

public struct LoopBookHeading<Cover: View>: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.dynamicTypeSize) private var type
    let title, metadata: String
    let titleStyle: AppTextStyle
    let byline, series: String?
    let onSeries: (() -> Void)?
    let onTitleVisibilityChange: ((Bool) -> Void)?
    let cover: Cover
    public init(title: String, titleStyle: AppTextStyle, metadata: String, byline: String?, series: String?,
                onSeries: (() -> Void)?, onTitleVisibilityChange: ((Bool) -> Void)? = nil,
                @ViewBuilder cover: () -> Cover) {
        self.title = title
        self.titleStyle = AppBookType.title(title, style: titleStyle)
        self.metadata = metadata
        self.byline = byline
        self.series = series
        self.onSeries = onSeries
        self.onTitleVisibilityChange = onTitleVisibilityChange
        self.cover = cover()
    }
    // Estimate wrapping at the regular phone title width before applying Dynamic Type.
    // Keep the entire name scrollable, even at accessibility sizes.
    private var phoneTitle: AppTextStyle {
        let lines = appMeasuredTextLines(title, style: titleStyle, width: titleStyle.size * 5)
        return lines.count > 10 ? AppBookType.title(title, style: LoopType.compactTitle) : titleStyle
    }
    public var body: some View {
        JacketLayout(largeText: type >= .xxxLarge) {
            ZStack { cover }.frame(maxWidth: .infinity, maxHeight: .infinity)
                .environment(\.detailJacket, true)
            VStack(alignment: .leading, spacing: AppLayout.headingGap) {
                Text(metadata).loopText(LoopBookLayout.overline).foregroundStyle(colors.action)
                ViewThatFits(in: .horizontal) {
                    Text(title).loopText(AppBookType.title(title, style: LoopType.wideTitle), naturalHeight: true).frame(minWidth: 250)
                    Text(title).loopText(phoneTitle)
                }.accessibilityAddTraits(.isHeader)
                .onGeometryChange(for: Bool.self) { $0.frame(in: .scrollView).maxY <= 0 } action: { above in
                    onTitleVisibilityChange?(above)
                }
                if let byline { Text(byline).loopText(LoopBookLayout.byline) }
                if let series {
                    if let onSeries {
                        Button(action: onSeries) {
                            HStack(spacing: AppLayout.smallGap) {
                                Text(series).loopText(LoopBookLayout.link)
                                LoopGlyph("right", size: 13)
                            }.frame(minHeight: 44)
                        }.buttonStyle(AppPress(contentColor: colors.action))
                    } else { Text(series).loopText(LoopBookLayout.link).foregroundStyle(colors.action) }
                }
            }.foregroundStyle(colors.onBackground).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

public struct LoopPrimaryAction: View {
    @Environment(\.loopColors) private var colors
    let label: String
    let icon: AppIcons
    let enabled: Bool
    let bookAction: Bool
    let action: () -> Void
    public init(_ label: String, icon: AppIcons, enabled: Bool = true, bookAction: Bool = false, action: @escaping () -> Void) {
        self.label = label
        self.icon = icon
        self.enabled = enabled
        self.bookAction = bookAction
        self.action = action
    }
    var endGlyph: some View {
        LoopGlyph(icon == .Check ? "check" : "next", size: 19, stroke: 2.1)
    }
    public var body: some View {
        Button(action: action) {
            AppActionWidth {
              HStack(spacing: AppLayout.actionGap) {
                if bookAction { LoopGlyph(icon == .GridView ? "grid" : "book", size: 21) }
                Text(label).loopText(bookAction ? LoopControlType.action : LoopType.action).multilineTextAlignment(bookAction ? .leading : .center)
                if bookAction { Spacer(minLength: .zero) }
                if icon == .Add { AppIcon(.Add, size: AppLayout.fieldIcon) } else { endGlyph }
            }.padding(.horizontal, bookAction ? LoopBookLayout.inset : AppLayout.inset).padding(.vertical, AppLayout.headingGap)
              .frame(maxWidth: .infinity, minHeight: bookAction ? 56 : 52)
            }
        }.buttonStyle(AppPress(morphPill: true, containerColor: colors.action, contentColor: colors.onAction))
            .disabled(!enabled)
    }
}

public struct LoopActionKey: View {
    @Environment(\.loopColors) private var colors
    let label: String
    let icon: AppIcons
    let enabled: Bool
    let action: () -> Void
    public init(_ label: String, icon: AppIcons, enabled: Bool, action: @escaping () -> Void) {
        self.label = label
        self.icon = icon
        self.enabled = enabled
        self.action = action
    }
    @ViewBuilder private var glyph: some View {
        switch icon {
        case .Check: LoopGlyph("finish", size: 23)
        case .History: LoopGlyph("redo", size: 23)
        case .Download: LoopGlyph("download", size: 23)
        case .DownloadDone: LoopGlyph("saved", size: 23)
        case .Clock: LoopGlyph("history", size: 23)
        case .Checklist: LoopGlyph("addlist", size: 23)
        default: AppIcon(icon, size: 23)
        }
    }

    public var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                glyph.foregroundStyle(colors.action).frame(width: 47, height: 47)
                    .background(colors.soft, in: Circle()).overlay { Circle().strokeBorder(colors.hair) }
                Text(label).loopText(LoopBookLayout.link).multilineTextAlignment(.center)
            }.frame(maxWidth: .infinity)
        }.buttonStyle(AppPress(contentColor: colors.onBackground)).disabled(!enabled)
    }
}

public struct LoopSectionTitle: View {
    @Environment(\.loopColors) private var colors
    let label: String
    public init(_ label: String) { self.label = label }
    public var body: some View {
        Text(label).loopText(LoopType.section).foregroundStyle(colors.onBackground).accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, AppLayout.inset).padding(.vertical, 12)
    }
}

public struct LoopProgress: View {
    @Environment(\.loopColors) private var colors
    let fraction: Double
    let ink: Color?
    public init(fraction: Double, ink: Color? = nil) {
        self.fraction = min(1, max(0, fraction))
        self.ink = ink
    }
    public var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                if let ink {
                    let end = proxy.size.width * fraction
                    Capsule().fill(ink.opacity(0.17)).frame(height: 6)
                    Capsule().fill(ink).frame(width: end, height: 6)
                    Circle().fill(ink).frame(width: 10, height: 10)
                        .background { Circle().fill(.white.opacity(0.33)).padding(-2) }
                        .offset(x: end - 5)
                } else {
                    Capsule().fill(colors.hair).frame(height: 5)
                    Capsule().fill(colors.action).frame(width: proxy.size.width * fraction, height: 5)
                    Capsule().fill(colors.action).frame(width: 4, height: 11)
                        .overlay { Capsule().stroke(colors.background, lineWidth: 2) }
                        .offset(x: max(0, proxy.size.width - 4) * fraction)
                }
            }.frame(maxHeight: .infinity)
        }.frame(height: 12).accessibilityHidden(true)
    }
}

public struct LoopMembershipRow<Leading: View>: View {
    @Environment(\.loopColors) private var colors
    let label, supporting: String
    let checked: Bool
    let action: () -> Void
    let leading: Leading
    public init(
        _ label: String, supporting: String, checked: Bool,
        @ViewBuilder leading: () -> Leading = { EmptyView() }, action: @escaping () -> Void
    ) {
        self.leading = leading()
        self.label = label
        self.supporting = supporting
        self.checked = checked
        self.action = action
    }
    public var body: some View {
        Button(action: action) {
            HStack(spacing: AppLayout.actionGap) {
                leading.accessibilityHidden(true)
                VStack(alignment: .leading, spacing: AppLayout.tinyGap) {
                    Text(label).loopText(LoopControlType.row)
                        .foregroundStyle(checked ? colors.action : colors.onBackground)
                    Text(supporting).loopText(LoopControlType.caption).foregroundStyle(colors.muted)
                }.frame(maxWidth: .infinity, alignment: .leading)
                LoopCheckMark(checked: checked)
            }.padding(.horizontal, AppLayout.inset).padding(.vertical, AppLayout.headingGap)
                .frame(minHeight: 57).contentShape(Rectangle())
        }.buttonStyle(AppPress(contentColor: colors.onBackground))
            .accessibilityValue(checked ? "Checked" : "Unchecked")
            .accessibilityAddTraits(checked ? .isSelected : [])
    }
}
