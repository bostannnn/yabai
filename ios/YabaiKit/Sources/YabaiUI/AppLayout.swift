import SwiftUI

/// The phone always uses Compact, including when these views are previewed on macOS.
public enum AppLayout {
    public static let minimumTouch: CGFloat = 44
    public static let actionMaxWidth: CGFloat = 360
    public static let gutter = DesignTokens.Spacing.gutterCompact
    public static let contentTop = DesignTokens.Spacing.contentTop
    public static let contentBottom = DesignTokens.Spacing.contentBottom
    public static let sectionGap = DesignTokens.Spacing.sectionGap
    public static let headingGap = DesignTokens.Spacing.headingGap
    public static let gridGap = DesignTokens.Spacing.gridGap
    public static let inset = DesignTokens.Spacing.inset
    public static let dialogInset = DesignTokens.Spacing.insetDialog
    public static let menuInset = DesignTokens.Spacing.insetMenu
    public static let sheetWidth = DesignTokens.Spacing.sheetWidth
    public static let listPaneWidth = DesignTokens.Spacing.listPaneWidth
    public static let rowRadius: CGFloat = 16
    public static let settingsIcon: CGFloat = 22
    public static let rowHeight = DesignTokens.Spacing.rowHeight
    public static let icon = DesignTokens.Spacing.icon
    public static let barHeight = DesignTokens.Spacing.barHeight
    public static let barContentInset = DesignTokens.Spacing.barTop + barHeight + DesignTokens.Spacing.barBottom
    // Component prose/drawings: AppButton, AppChip, AppPanelHeader, AppSearchField and AppMenu.
    public static let buttonHeight: CGFloat = 40
    public static let iconButtonSize: CGFloat = 40 // components/bundle.css: visible control.
    public static let iconTouchSize: CGFloat = 48 // Same CSS: 48 target around the 40 visible control.
    public static let chipHeight: CGFloat = 36
    public static let chipCloseIcon = icon / 2
    public static let smallIcon: CGFloat = 18
    public static let fieldIcon: CGFloat = 20
    public static let hairline: CGFloat = 1
    public static let smallGap: CGFloat = 4
    public static let tinyGap: CGFloat = 2
    public static let countGap: CGFloat = 6
    public static let actionGap: CGFloat = 10
    public static let controlInset: CGFloat = 12
    public static let searchLeadingInset: CGFloat = 12 // components/bundle.css .yb-search.
    public static let searchTrailingInset = gridGap
    public static let sheetLabelTop: CGFloat = 14 // AppSideSheet/README.md.
    public static let menuItemHeight: CGFloat = 44
    public static let menuSupportingHeight: CGFloat = 56
    public static let menuWidth: CGFloat = 300 // layout.md, Surfaces.
    public static let dialogButtonHeight: CGFloat = 42 // AppDialog.kt.
    public static let dialogLeadingSize: CGFloat = 52
    public static let dialogListMinHeight: CGFloat = 240
    public static let dialogListMaxHeight: CGFloat = 420
    public static let fieldHeight: CGFloat = 48 // Loop single-line editor, excluding label and underline.
    public static let progressHeight: CGFloat = 4 // AppProgressBar/README.md (Kotlin's 6 loses).
    public static let progressRingWidth: CGFloat = 2
    public static let statusHeight: CGFloat = 28
    public static let statusRingWidth: CGFloat = 1.5
    public static let sliderTrackHeight: CGFloat = 18 // AppControls.kt.
    public static let sliderHandleWidth: CGFloat = 4
    public static let sliderHandleHeight: CGFloat = 28
    public static let sliderHandleRadius: CGFloat = 3
    public static let roundCheckSize: CGFloat = 22
    public static let checkIconFraction: CGFloat = 0.72
    public static let disabledAlpha = 0.38
    public static let countAlpha = 0.70 // AppChip/README.md and tokens.json.
    public static let dividerAlpha = 0.6
    public static let accentRailWidth: CGFloat = 4 // UnifiedReaderThemeTokens.kt, accent stripe (not navigation).
    public static let alphabetRailWidth: CGFloat = 28 // UnifiedReaderThemeTokens.kt.
    public static let centreMaxWidth: CGFloat = 640 // AppTopBar/README.md.
    public static let coverSpineCorner: CGFloat = 2 // AppBookType.kt.
    public static let coverEdgeCorner: CGFloat = 5
    public static let coverElevation: CGFloat = 6
    public static let coverPileStep: CGFloat = 4
    public static let coverSpineReach: CGFloat = 0.09
}
public func appGutter() -> CGFloat { AppLayout.gutter }

#Preview { KitPreview { AppPanel { Text("Compact gutter").padding(AppLayout.gutter) } } }

/// Use the actual space offered to the action, including in a narrow sheet.
struct AppActionWidth: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let label = subviews.first else { return .zero }
        let width = proposal.width.map { $0 > 480 ? AppLayout.actionMaxWidth : $0 }
        let size = label.sizeThatFits(.init(width: width, height: proposal.height))
        return CGSize(width: width ?? size.width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: .init(bounds.size))
    }
}
