import SwiftUI

public struct LoopChoice: View {
    @Environment(\.loopColors) private var colors
    let label: String
    let icon: AppIcons
    let selected, enabled: Bool
    let detail: String?
    let action: () -> Void
    public init(_ label: String, icon: AppIcons, selected: Bool, enabled: Bool = true,
                detail: String? = nil, action: @escaping () -> Void) {
        self.detail = detail
        self.label = label
        self.icon = icon
        self.selected = selected
        self.enabled = enabled
        self.action = action
    }
    public var body: some View {
        let ink = selected ? colors.action : colors.onBackground
        AppCoverButton(label, action: action) {
            HStack(spacing: AppLayout.headingGap) {
                AppIcon(icon, size: 19).foregroundStyle(selected ? ink : colors.muted)
                VStack(alignment: .leading, spacing: AppLayout.smallGap) {
                    Text(label).loopText(LoopControlType.hint.adjusted(weight: 690)).foregroundStyle(ink)
                    if let detail { Text(detail).loopText(LoopType.caption).foregroundStyle(colors.muted) }
                }
                if selected { LoopGlyph("check", size: 16, stroke: 2.7).foregroundStyle(ink) }
            }.frame(maxWidth: .infinity, minHeight: AppLayout.iconTouchSize, alignment: .leading)
        }.disabled(!enabled).accessibilityAddTraits(selected ? .isSelected : [])
    }
}

public extension EnvironmentValues {
    @Entry var loopScaleJacket: AnyView? = nil
}

public struct LoopCoverScale: View {
    @Environment(\.loopScaleJacket) private var jacket
    @Environment(\.loopColors) private var colors
    @Environment(\.dynamicTypeSize) private var type
    let labels: [String]
    let index: Int
    let select: (Int) -> Void
    public init(labels: [String], index: Int, select: @escaping (Int) -> Void) {
        self.labels = labels
        self.index = index
        self.select = select
    }
    public var body: some View {
        if labels.indices.contains(index) {
            VStack(spacing: AppLayout.headingGap) {
                HStack {
                    Text("Cover size").loopText(LoopType.action).foregroundStyle(colors.onBackground)
                    Spacer()
                    Text(labels[index]).loopText(LoopType.caption).foregroundStyle(colors.muted)
                }
                if type >= .xxLarge {
                    VStack(spacing: .zero) {
                        ForEach(labels.indices, id: \.self) { i in
                            LoopChoice(labels[i], icon: .MenuBook, selected: i == index) { select(i) }
                        }
                    }
                } else {
                    HStack(spacing: AppLayout.smallGap) {
                        ForEach(labels.indices, id: \.self) { i in stop(i) }
                    }
                }
            }.accessibilityElement(children: .contain)
                .accessibilityLabel("Cover size").accessibilityValue(labels[index])
                .accessibilityAdjustableAction { direction in
                    let next = index + (direction == .increment ? 1 : -1)
                    if labels.indices.contains(next) { select(next) }
                }
        }
    }
    private func stop(_ i: Int) -> some View {
        let width = CGFloat(14 + i * 5)
        return LoopGraphicChoice(labels[i], selected: index == i, compact: true, action: { select(i) }) {
            Group {
                if let jacket { jacket } else {
                    RoundedRectangle(cornerRadius: 3).fill(colors.action)
                        .overlay(alignment: .leading) { Rectangle().fill(colors.onAction.opacity(0.26)).frame(width: 3) }
                        .overlay { Circle().stroke(colors.onAction).frame(width: width * 0.42) }
                }
            }
                .frame(width: width, height: width * 1.5)
                .clipShape(RoundedRectangle(cornerRadius: 3)).accessibilityHidden(true)
                .frame(height: 52, alignment: .bottom)
        }
    }
}

/// A graphic and a caption share one hit target. The five-stop jacket scale
/// uses compact captions, while a three-way layout selector uses regular ones.
public struct LoopGraphicChoice<Graphic: View>: View {
    @Environment(\.loopColors) private var colors
    let label: String
    let selected: Bool
    let compact: Bool
    let action: () -> Void
    let graphic: Graphic

    public init(_ label: String, selected: Bool, compact: Bool = false,
                action: @escaping () -> Void, @ViewBuilder graphic: () -> Graphic) {
        self.label = label
        self.selected = selected
        self.compact = compact
        self.action = action
        self.graphic = graphic()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14)
        let style = compact ? LoopType.caption.adjusted(size: 11, lineHeight: 15) : LoopType.caption
        let idle = compact ? colors.muted : colors.onBackground
        AppCoverButton(label, action: action) {
            VStack(spacing: compact ? AppLayout.headingGap : 6) {
                graphic.accessibilityHidden(true)
                Text(label).loopText(style)
            }
            .foregroundStyle(selected ? colors.action : idle)
            .frame(maxWidth: .infinity)
            .padding(.vertical, AppLayout.headingGap)
            .frame(minHeight: 62)
            .background(selected ? colors.wash : Color.clear, in: shape)
            .background(compact ? Color.clear : colors.soft, in: shape)
            .overlay { if selected { shape.strokeBorder(colors.edge) } }
        }.accessibilityAddTraits(selected ? .isSelected : [])
    }
}

public struct LoopDoneButton: View {
    let action: () -> Void
    public init(action: @escaping () -> Void) { self.action = action }
    public var body: some View {
        LoopFooterButton("Done", action: action)
    }
}

public struct LoopCountOption {
    let label: String
    let count: Int?
    let selected: Bool
    public init(label: String, count: Int?, selected: Bool) {
        self.label = label
        self.count = count
        self.selected = selected
    }
}

private enum CountBandDefaults {
    static let count = LoopControlType.style(28, AppWeight.heading, -1.4).adjusted(lineHeight: 36)
    static let track: CGFloat = 5
    static let check: CGFloat = 16
}

public struct LoopCountBands: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.dynamicTypeSize) private var type
    let options: [LoopCountOption]
    let toggle: (Int) -> Void
    public init(options: [LoopCountOption], toggle: @escaping (Int) -> Void) {
        self.options = options
        self.toggle = toggle
    }
    public var body: some View {
        let total = max(1, options.reduce(CGFloat.zero) { $0 + CGFloat($1.count ?? 0) })
        let layout = type >= .xxLarge
            ? AnyLayout(VStackLayout(spacing: AppLayout.headingGap))
            : AnyLayout(HStackLayout(alignment: .top, spacing: .zero))
        layout {
            ForEach(options.indices, id: \.self) { i in
                let option = options[i]
                let accent = i == 0 ? colors.action : i == 1 ? colors.positive : colors.spot
                let count = option.count.map { appCount(Int32(clamping: $0)) } ?? "–"
                AppCoverButton(option.label, action: { toggle(i) }) {
                    VStack(alignment: .leading, spacing: .zero) {
                        GeometryReader { bounds in
                            let share = min(1, max(0, CGFloat(option.count ?? 0) / total))
                            colors.hair.overlay(alignment: .leading) {
                                accent.frame(width: bounds.size.width * share)
                            }.clipShape(Capsule())
                        }.frame(height: CountBandDefaults.track)
                        HStack(spacing: .zero) {
                            Text(count).loopText(CountBandDefaults.count).foregroundStyle(option.selected ? accent : colors.onBackground)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if option.selected {
                                LoopGlyph("check", size: CountBandDefaults.check).foregroundStyle(accent)
                            }
                        }
                        Text(option.label).loopText(LoopControlType.caption)
                            .foregroundStyle(option.selected ? accent : colors.muted)
                    }
                    .multilineTextAlignment(.leading).padding(AppLayout.headingGap)
                }
                .accessibilityAddTraits(option.selected ? .isSelected : [])
                .disabled(!option.selected && option.count == 0)
                .accessibilityValue(option.count == nil ? "" : count)
            }
        }
    }
}

/// Shared by the comics reader and the component fixture. At large type, each
/// choice gets its own row so all labels and selected states remain readable.
package struct LoopPageLayoutChoices<Option: Equatable>: View {
    @Environment(\.dynamicTypeSize) private var type
    let options: [Option]
    let selected: Option
    let label: (Option) -> String
    let glyph: (Option) -> String
    let choose: (Option) -> Void

    package init(_ options: [Option], selected: Option, label: @escaping (Option) -> String,
                 glyph: @escaping (Option) -> String, choose: @escaping (Option) -> Void) {
        self.options = options
        self.selected = selected
        self.label = label
        self.glyph = glyph
        self.choose = choose
    }
    package var body: some View {
        let layout = type >= .xxLarge ? AnyLayout(VStackLayout(spacing: 7)) : AnyLayout(HStackLayout(spacing: 7))
        layout {
            ForEach(options.indices, id: \.self) { i in
                let option = options[i]
                LoopGraphicChoice(label(option), selected: selected == option, action: { choose(option) }) {
                    LoopGlyph(glyph(option), size: 19)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}
