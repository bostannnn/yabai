import SwiftUI

/// Wrapping chips, with the system's heading gap in both directions.
public struct AppFlowRow: Layout {
    private let horizontal, vertical: CGFloat
    public init(horizontal: CGFloat = AppLayout.headingGap, vertical: CGFloat = AppLayout.headingGap) {
        self.horizontal = horizontal
        self.vertical = vertical
    }
    private func rows(_ proposal: ProposedViewSize, _ subviews: Subviews) -> ([[Int]], [CGSize]) {
        let sizes = subviews.map { $0.sizeThatFits(.init(width: proposal.width, height: nil)) }
        let width = proposal.width ?? .infinity
        var rows: [[Int]] = [[]]
        var used: CGFloat = 0
        for index in sizes.indices {
            let gap = rows[rows.count - 1].isEmpty ? 0 : horizontal
            if used + gap + sizes[index].width > width && !rows[rows.count - 1].isEmpty {
                rows.append([]); used = 0
            }
            if !rows[rows.count - 1].isEmpty { used += horizontal }
            rows[rows.count - 1].append(index); used += sizes[index].width
        }
        return (rows, sizes)
    }
    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let (rows, sizes) = rows(proposal, subviews)
        return CGSize(width: proposal.width ?? rows.map { row in row.reduce(CGFloat.zero) { $0 + sizes[$1].width } + CGFloat(max(0, row.count - 1)) * horizontal }.max() ?? 0,
                      height: rows.reduce(CGFloat.zero) { $0 + ($1.map { sizes[$0].height }.max() ?? 0) } + CGFloat(max(0, rows.count - 1)) * vertical)
    }
    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (rows, sizes) = rows(.init(width: bounds.width, height: proposal.height), subviews)
        var y = bounds.minY
        for row in rows {
            var x = bounds.minX
            for index in row {
                subviews[index].place(at: .init(x: x, y: y), proposal: .init(sizes[index]))
                x += sizes[index].width + horizontal
            }
            y += (row.map { sizes[$0].height }.max() ?? 0) + vertical
        }
    }
}
