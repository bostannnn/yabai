import SwiftUI

/// The source menu stays mounted as the status changes. Reserve the entire
/// retry target before compressing the source, and never show half a word.
package struct LibraryHeadingLayout: Layout {
    package init() {}

    static func widths(available: CGFloat, source: CGFloat, status: CGFloat) -> (source: CGFloat, status: CGFloat) {
        let badge = source + AppLayout.headingGap + status <= available ? status : AppLayout.iconTouchSize
        return (min(source, max(0, available - AppLayout.headingGap - badge)), badge)
    }

    private func sizes(width: CGFloat?, subviews: Subviews) -> [CGSize] {
        guard let menu = subviews.first else { return [] }
        guard subviews.count == 2, let badge = subviews.last else {
            return [menu.sizeThatFits(.init(width: width, height: nil))]
        }
        let widths = Self.widths(available: width ?? .infinity,
                                 source: menu.sizeThatFits(.unspecified).width,
                                 status: badge.sizeThatFits(.unspecified).width)
        return [menu.sizeThatFits(.init(width: widths.source, height: nil)),
                badge.sizeThatFits(.init(width: widths.status, height: nil))]
    }

    package func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = sizes(width: proposal.width, subviews: subviews)
        let gap = sizes.count == 2 ? AppLayout.headingGap : 0
        return CGSize(width: sizes.reduce(gap) { $0 + $1.width }, height: sizes.map(\.height).max() ?? 0)
    }

    package func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (view, size) in zip(subviews, sizes(width: bounds.width, subviews: subviews)) {
            view.place(at: CGPoint(x: x, y: bounds.midY), anchor: .leading, proposal: ProposedViewSize(size))
            x += size.width + AppLayout.headingGap
        }
    }
}
