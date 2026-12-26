import SwiftUI

public enum LoopJacketDefaults {
    public static let header: CGFloat = 22
    public static let grid: CGFloat = 22
    public static let row: CGFloat = 26
    public static let result: CGFloat = 31
    public static let corner: CGFloat = 3
    static let step: CGFloat = 0.44
    static let ratio: CGFloat = 1.5
    static let ring: CGFloat = 2
    static let ringGap: CGFloat = 2
    static let choiceHeight: CGFloat = 50
    static let rowHeight: CGFloat = 62
    static let check: CGFloat = 17
    static let name = LoopControlType.style(16, AppWeight.strong, -0.3).adjusted(lineHeight: 21)
    static let choice = LoopControlType.style(14, AppWeight.strong, -0.3).adjusted(lineHeight: 18)

    public static func columns(_ size: DynamicTypeSize) -> Int { size > .large ? 1 : 2 }
}

/// Reserve all slots even while covers load. Only the visible group gets a ring.
public struct LoopJackets<Cover: View>: View {
    @Environment(\.loopColors) private var colors
    private let width: CGFloat
    private let slots, shown: Int
    private let picked: Bool
    private let cover: (Int) -> Cover

    public init(count: Int, width: CGFloat, slots: Int? = nil, picked: Bool = false,
                @ViewBuilder cover: @escaping (Int) -> Cover) {
        self.width = width
        self.slots = max(0, slots ?? count)
        shown = max(0, min(count, self.slots))
        self.picked = picked
        self.cover = cover
    }

    private func span(_ count: Int) -> CGFloat {
        width + width * LoopJacketDefaults.step * CGFloat(max(0, count - 1))
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: LoopJacketDefaults.corner, style: .circular)
        let height = width * LoopJacketDefaults.ratio
        ZStack(alignment: .leading) {
            if shown == 0 { shape.fill(colors.soft).frame(width: width, height: height) }
            ForEach((0..<shown).reversed(), id: \.self) { index in
                cover(index)
                    .frame(width: width, height: height)
                    .clipShape(shape)
                    .overlay { shape.strokeBorder(colors.highContrast ? colors.muted : .black.opacity(0.18)) }
                    .padding(.leading, width * LoopJacketDefaults.step * CGFloat(index))
            }
        }
        .frame(width: span(shown), height: height, alignment: .leading)
        .overlay {
            if picked {
                let reach = LoopJacketDefaults.ringGap + LoopJacketDefaults.ring
                RoundedRectangle(cornerRadius: LoopJacketDefaults.corner + reach, style: .circular)
                    .strokeBorder(colors.action, lineWidth: LoopJacketDefaults.ring).padding(-reach)
            }
        }
        .frame(width: span(slots), alignment: .leading)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct LoopChoiceEnd: View {
    @Environment(\.loopColors) private var colors
    let selected: Bool
    let count: Int?
    var size = LoopJacketDefaults.check

    static func spoken(_ label: String, _ count: Int?) -> String {
        label + (count.map { ", " + appCount(Int32(clamping: $0)) } ?? "")
    }

    var body: some View {
        if selected {
            LoopGlyph("check", size: size).foregroundStyle(colors.action)
        } else if let count {
            Text(appCount(Int32(clamping: count))).loopText(LoopControlType.caption)
                .monospacedDigit().foregroundStyle(colors.muted)
        }
    }
}

public struct LoopJacketChoice<Jackets: View>: View {
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.loopColors) private var colors
    private let label: String
    private let selected, enabled: Bool
    private let count: Int?
    private let onToggle: () -> Void
    private let jackets: Jackets

    public init(_ label: String, selected: Bool, count: Int?, enabled: Bool = true,
                onToggle: @escaping () -> Void, @ViewBuilder jackets: () -> Jackets = { EmptyView() }) {
        self.label = label
        self.selected = selected
        self.count = count
        self.enabled = enabled
        self.onToggle = onToggle
        self.jackets = jackets()
    }

    public var body: some View {
        AppCoverButton(LoopChoiceEnd.spoken(label, count), action: onToggle) {
            HStack(spacing: AppLayout.actionGap) {
                jackets.accessibilityHidden(true)
                Text(label).loopText(LoopJacketDefaults.choice).lineLimit(size.isAccessibilitySize ? nil : 2)
                    .multilineTextAlignment(.leading).foregroundStyle(selected ? colors.action : colors.onBackground)
                    .frame(maxWidth: .infinity, alignment: .leading)
                LoopChoiceEnd(selected: selected, count: count)
            }.frame(minHeight: LoopJacketDefaults.choiceHeight)
        }
        .disabled(!enabled).accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityValue(selected ? "Checked" : "Unchecked")
    }
}

public struct LoopJacketRow<Jackets: View>: View {
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.loopColors) private var colors
    private let title, supporting: String
    private let onClick: () -> Void
    private let jackets: Jackets

    public init(_ title: String, supporting: String, onClick: @escaping () -> Void,
                @ViewBuilder jackets: () -> Jackets) {
        self.title = title
        self.supporting = supporting
        self.onClick = onClick
        self.jackets = jackets()
    }

    public var body: some View {
        AppCoverButton("\(title), \(supporting)", action: onClick) {
            HStack(spacing: AppBookRowDefaults.coverGap) {
                jackets.accessibilityHidden(true)
                VStack(alignment: .leading, spacing: AppLayout.tinyGap) {
                    Text(title).loopText(LoopJacketDefaults.name).foregroundStyle(colors.onBackground)
                        .lineLimit(size.isAccessibilitySize ? nil : 2)
                    Text(supporting).loopText(AppBookRowDefaults.lineStyle).foregroundStyle(colors.muted)
                }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                LoopGlyph("diagonal", size: LoopJacketDefaults.check).foregroundStyle(colors.muted)
            }
            .padding(.vertical, AppCheckRowDefaults.verticalPadding)
            .frame(minHeight: LoopJacketDefaults.rowHeight)
        }
    }
}
