import SwiftUI

public struct AppSectionHeading: View {
    @Environment(\.loopColors) private var loop
    @Environment(\.appTheme) private var theme
    let text: String
    let count: String?
    let countBelow: Bool
    let wraps: Bool
    let titleStyle: AppTextStyle
    let onChoose: (() -> Void)?

    /// `wraps` puts the count under the name only where one line is too narrow for both.
    public init(_ text: String, count: String? = nil, countBelow: Bool = false, wraps: Bool = false,
                titleStyle: AppTextStyle = AppTypography.sectionHeading, onChoose: (() -> Void)? = nil) {
        self.onChoose = onChoose
        self.text = text
        self.count = count
        self.countBelow = countBelow
        self.wraps = wraps
        self.titleStyle = titleStyle
    }

    public var body: some View {
        if let onChoose {
            Button(action: onChoose) {
                HeadingLine {
                    title.lineLimit(2)
                    number.lineLimit(1)
                    arrow
                }
                .frame(minHeight: AppLayout.iconTouchSize, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(AppPress())
            .accessibilityLabel(text).accessibilityValue(count ?? "")
            .accessibilityHint("Choose what shows").accessibilityAddTraits(.isHeader)
        } else {
            plain
        }
    }

    private var arrow: some View {
        AppIcon(.KeyboardArrowDown, size: AppLayout.menuArrowSize)
            .foregroundStyle(loop.muted).accessibilityHidden(true)
    }

    private var plain: some View {
        Group {
            if wraps {
                HeadingLine { labels }
            } else if countBelow {
                VStack(alignment: .leading, spacing: 0) { labels }
            } else {
                HStack(spacing: AppLayout.headingGap) { labels }
            }
        }.lineLimit(1).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var labels: some View { title; number }
    private var title: some View {
        Text(text).appTextStyle(titleStyle).foregroundStyle(theme.colors[.labelAccent].color)
    }
    @ViewBuilder private var number: some View {
        if let count {
            Text(count).appTextStyle(AppTypography.sectionCount).monospacedDigit().foregroundStyle(loop.muted)
        }
    }
}

/// The name and what follows it on one line, or the rest under the name where the line is too narrow.
///
/// `ViewThatFits` measures one line, and on an iPhone a frame around it can offer a width rounded just below that line
/// when it places it. The two-line version then stood centred in the one-line space. This measures and places by one
/// rule, with a point to spare.
private struct HeadingLine: Layout {
    private static let slack: CGFloat = 1

    private func frames(width: CGFloat?, subviews: Subviews) -> (rects: [CGRect], name: ProposedViewSize) {
        guard let name = subviews.first else { return ([], .unspecified) }
        let gap = AppLayout.headingGap
        let ideal = subviews.map { $0.sizeThatFits(.unspecified) }
        let line = ideal.reduce(-gap) { $0 + gap + $1.width }
        let available = width.flatMap { $0.isFinite ? $0 + Self.slack : nil } ?? line
        let inline = line <= available
        let proposal = inline ? ProposedViewSize.unspecified : ProposedViewSize(width: available, height: nil)
        let first = inline ? ideal[0] : name.sizeThatFits(proposal)
        let row = inline ? ideal[...] : ideal.dropFirst()
        let height = row.map(\.height).max() ?? 0
        var x: CGFloat = 0
        let top = inline ? 0 : first.height
        let rects = row.map { size in
            defer { x += size.width + gap }
            return CGRect(x: x, y: top + (height - size.height) / 2, width: size.width, height: size.height)
        }
        return (inline ? rects : [CGRect(origin: .zero, size: first)] + rects, proposal)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        frames(width: proposal.width, subviews: subviews).rects.reduce(CGRect.zero) { $0.union($1) }.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let layout = frames(width: bounds.width, subviews: subviews)
        for (index, frame) in layout.rects.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                                  anchor: .topLeading, proposal: index == 0 ? layout.name : .unspecified)
        }
    }
}
#Preview { KitPreview { AppSectionHeading("All books", count: "1,474"); AppSectionHeading("Your lists") } }
