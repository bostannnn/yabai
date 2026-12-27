import SwiftUI

public extension EnvironmentValues {
    @Entry var loopAmbientActive = true
}

public enum LoopReadingLayout {
    public static let title = DesignTokens.Typography.panelTitle.adjusted(size: 40, lineHeight: 41, weight: 850)
    public static let gridByline = LoopType.body.adjusted(size: 13, lineHeight: 17, weight: 420)
    public static let catalogHeading = LoopType.section.adjusted(size: 22, lineHeight: 28)
    public static let gridTitle = LoopType.body.adjusted(size: 14, lineHeight: 17, weight: 720)
    public static let largerGridTitle = gridTitle.adjusted(size: 17, lineHeight: 19)
    public static let shelfByline = LoopType.caption.adjusted(lineHeight: 17, weight: 450)
    public static let bookProgress = LoopType.caption.adjusted(size: 12, lineHeight: 15, weight: AppWeight.strong)
    public static let gridRowGap: CGFloat = 22
    public static let gridTrackHeight: CGFloat = 3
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

public enum LoopLight {
    public static let ink = Color(.sRGB, red: 0.0784, green: 0.0706, blue: 0.0745)
}
