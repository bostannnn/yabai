import SwiftUI

/// A command stays mounted while the heading, count or dynamic type changes.
public struct LoopCommandPair: Layout {
    let spread: Bool
    public init(spread: Bool = false) { self.spread = spread }

    private func frames(width: CGFloat?, subviews: Subviews) -> [CGRect] {
        let ideal = subviews.map { $0.sizeThatFits(.unspecified) }
        guard ideal.count == 2 else { return [] }
        let gap = AppLayout.controlInset
        let needed = ideal[0].width + gap + ideal[1].width
        let available = width.flatMap { $0.isFinite ? $0 : nil } ?? needed
        if needed <= available {
            let height = max(ideal[0].height, ideal[1].height)
            let x = spread ? available - ideal[1].width : ideal[0].width + gap
            return ideal.enumerated().map { index, size in
                CGRect(x: index == 0 ? 0 : x, y: (height - size.height) / 2, width: size.width, height: size.height)
            }
        }
        let proposal = ProposedViewSize(width: available, height: nil)
        let sizes = subviews.map { $0.sizeThatFits(proposal) }
        return [CGRect(origin: .zero, size: sizes[0]),
                CGRect(x: 0, y: sizes[0].height + gap, width: sizes[1].width, height: sizes[1].height)]
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rects = frames(width: proposal.width, subviews: subviews)
        let measured = rects.reduce(CGRect.null) { $0.union($1) }
        return CGSize(width: spread && proposal.width?.isFinite == true ? proposal.width ?? measured.width : measured.width,
                      height: measured.height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (child, frame) in zip(subviews, frames(width: bounds.width, subviews: subviews)) {
            child.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                        anchor: .topLeading, proposal: ProposedViewSize(frame.size))
        }
    }
}

public struct LoopCatalogCommand: View {
    @Environment(\.loopColors) private var colors
    let label: String
    let count: Int?
    let prefix: String?
    let icon: AppIcons
    let active: Bool
    let action: () -> Void

    public init(_ label: String, icon: AppIcons, count: Int? = nil, prefix: String? = nil,
                active: Bool = false, action: @escaping () -> Void) {
        self.label = label
        self.count = count
        self.icon = icon
        self.prefix = prefix
        self.active = active
        self.action = action
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusControl)
        Button(action: action) {
            HStack(spacing: AppLayout.countGap) {
                if count != nil { AppIcon(icon, size: AppLayout.smallIcon) }
                if let prefix { Text(prefix).foregroundStyle(colors.muted) }
                Text(label)
                if let count {
                    if count > 0 {
                        Text(String(count)).monospacedDigit().foregroundStyle(colors.onAction)
                            .padding(.horizontal, AppLayout.countGap)
                            .background(colors.action, in: Capsule())
                    }
                } else {
                    AppIcon(icon, size: AppLayout.smallIcon).foregroundStyle(colors.action)
                }
            }
            .appTextStyle(AppTypography.chip)
            .appDynamicType()
            .foregroundStyle(colors.onBackground)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, AppLayout.controlInset)
            .padding(.vertical, AppLayout.smallGap)
            .frame(minHeight: AppLayout.menuItemHeight)
            .background(count == nil ? colors.raised : Color.clear, in: shape)
            .overlay {
                if count != nil || colors.highContrast {
                    shape.strokeBorder(colors.highContrast ? colors.onBackground : active ? colors.action : colors.muted,
                                       lineWidth: colors.highContrast || active ? AppLayout.progressRingWidth : AppLayout.hairline)
                }
            }
            .contentShape(shape)
        }.buttonStyle(AppPress())
    }
}
