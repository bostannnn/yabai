import SwiftUI

public struct AppTopBarCentredPlacement: Equatable, Hashable, Sendable {
    public let x: Int
    public let width: Int
}
public func appTopBarCentredPlacement(barWidth: Int, leadingWidth: Int, trailingWidth: Int, maxCentreWidth: Int, gap: Int) -> AppTopBarCentredPlacement {
    let start = leadingWidth > 0 ? leadingWidth + gap : 0
    let end = barWidth - (trailingWidth > 0 ? trailingWidth + gap : 0)
    let width = min(maxCentreWidth, max(0, end - start))
    let centred = (barWidth - width) / 2
    return .init(x: max(start, min(centred, max(start, end - width))), width: width)
}
private struct CentredBarLayout: Layout {
    var maxCentreWidth: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? maxCentreWidth, height: AppLayout.barHeight)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 3 else { return }
        let leading = subviews[0].sizeThatFits(.unspecified), trailing = subviews[2].sizeThatFits(.unspecified)
        let placement = appTopBarCentredPlacement(barWidth: Int(bounds.width), leadingWidth: Int(leading.width),
                                                  trailingWidth: Int(trailing.width), maxCentreWidth: Int(maxCentreWidth), gap: Int(AppLayout.smallGap))
        let widths = [leading.width, CGFloat(placement.width), trailing.width]
        let xs = [CGFloat.zero, CGFloat(placement.x), bounds.width - trailing.width]
        for i in 0..<3 {
            // Layout mirrors these logical coordinates for right-to-left environments.
            let x = xs[i]
            subviews[i].place(at: CGPoint(x: bounds.minX + x, y: bounds.midY), anchor: .leading,
                              proposal: ProposedViewSize(width: widths[i], height: bounds.height))
        }
    }
}
/// Retained for custom in-content bars; top-level phone toolbars use AppTopBar instead.
public struct AppTopBarCentredRow<Leading: View, Centre: View, Trailing: View>: View {
    let leading: Leading; let centre: Centre; let trailing: Trailing; let centreMaxWidth: CGFloat
    public init(centreMaxWidth: CGFloat = AppLayout.centreMaxWidth, @ViewBuilder leading: () -> Leading,
                @ViewBuilder trailing: () -> Trailing, @ViewBuilder centre: () -> Centre) {
        self.centreMaxWidth = centreMaxWidth; self.leading = leading(); self.centre = centre(); self.trailing = trailing()
    }
    public var body: some View {
        CentredBarLayout(maxCentreWidth: centreMaxWidth) {
            HStack(spacing: 0) { leading }
            ZStack { centre }
            HStack(spacing: 0) { trailing }
        }
    }
}
#Preview { KitPreview { AppTopBarCentredRow { AppIcon(.ArrowBack) } trailing: { AppIcon(.MoreHoriz) } centre: { Text("A page") } } }
