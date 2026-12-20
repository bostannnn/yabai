import SwiftUI

public extension EnvironmentValues {
    @Entry var joinedChips = false
}

public struct AppChip: View {
    @Environment(\.loopSheet) private var sheet
    @Environment(\.joinedChips) private var joined
    @Environment(\.loopColors) private var loop
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.bookFactLinks) private var bookFact
    @GestureState private var pressed = false
    let prefix: String?; let badgeCount: Int?
    let label: String; let selected: Bool; let enabled: Bool; let count: Int32?
    let leadingIcon: AppIcons?; let trailingIcon: AppIcons?; let onClick: () -> Void
    let onLongClick: (() -> Void)?; let onLongClickLabel: String
    public init(_ label: String, selected: Bool, enabled: Bool = true, count: Int32? = nil,
                prefix: String? = nil, badgeCount: Int? = nil, leadingIcon: AppIcons? = nil, trailingIcon: AppIcons? = nil,
                onLongClick: (() -> Void)? = nil, onLongClickLabel: String = "More options", onClick: @escaping () -> Void) {
        self.prefix = prefix; self.badgeCount = badgeCount
        self.label = label; self.selected = selected; self.enabled = enabled; self.count = count
        self.leadingIcon = leadingIcon; self.trailingIcon = trailingIcon; self.onClick = onClick
        self.onLongClick = onLongClick; self.onLongClickLabel = onLongClickLabel
    }
    @ViewBuilder private var face: some View {
        if bookFact {
            HStack(spacing: AppLayout.countGap) {
                Text(label).loopText(LoopBookLayout.fact)
                if trailingIcon != nil { LoopGlyph("diagonal", size: 12).opacity(0.75) }
            }
            .foregroundStyle(trailingIcon != nil ? loop.action : loop.onBackground)
            .frame(minHeight: AppLayout.iconTouchSize)
        } else { standardFace }
    }
    private var standardFace: some View {
        HStack(spacing: AppLayout.countGap) {
            if let leadingIcon {
                AppIcon(leadingIcon, size: AppLayout.smallIcon)
                    .modifier(AppForegroundColor(color: joined && !selected ? loop.highlight : nil))
            }
            if let prefix { Text(prefix).appTextStyle(AppTypography.chip).opacity(0.72) }
            Text(label).appTextStyle(sheet ? LoopControlType.label : AppTypography.chip)
            if let badgeCount, badgeCount > 0 {
                Text(String(badgeCount)).appTextStyle(DesignTokens.Typography.labelSmall).monospacedDigit()
                    .padding(.horizontal, AppLayout.smallGap).frame(minWidth: 20, minHeight: 20)
                    .foregroundStyle(loop.onAction).background(loop.action, in: Capsule())
            }
            if let count { Text(appCount(count)).appTextStyle(DesignTokens.Typography.count).monospacedDigit().opacity(AppLayout.countAlpha) }
            if let trailingIcon { AppIcon(trailingIcon, size: AppLayout.smallIcon) }
        }.lineLimit(sheet ? nil : 1).padding(.horizontal, sheet ? 10 : AppLayout.gridGap)
            .frame(minHeight: sheet ? 40 : AppLayout.chipHeight)
            .background(sheet ? (selected ? loop.wash : loop.soft) : theme.colors[.primaryContainer].color.opacity(selected ? 1 : 0),
                        in: RoundedRectangle(cornerRadius: sheet ? 11 : AppLayout.chipHeight / 2))
            .overlay {
                if sheet && (selected || loop.highContrast) {
                    RoundedRectangle(cornerRadius: 11).strokeBorder(loop.edge)
                } else if !sheet && !selected && !joined {
                    Capsule().strokeBorder(theme.colors[.outlineVariant].color, lineWidth: AppLayout.hairline)
                }
            }
            .foregroundStyle(sheet ? (selected ? loop.action : loop.onBackground)
                                   : (joined && !selected ? loop.onBackground : theme.colors[selected ? .onPrimaryContainer : .onSurfaceVariant].color))
    }
    public var body: some View {
        Group {
            if let onLongClick {
                // ExclusiveGesture prevents a completed hold from also invoking the tap action.
                face.contentShape(Capsule()).opacity(enabled ? (reduceMotion && pressed ? 0.72 : 1) : AppLayout.disabledAlpha)
                    .scaleEffect(pressed && !reduceMotion ? AppMotion.pressedScale : 1)
                    .animation(reduceMotion ? nil : AppMotion.spatialFast, value: pressed)
                    .simultaneousGesture(DragGesture(minimumDistance: 0).updating($pressed) { _, value, _ in value = enabled })
                    .gesture(LongPressGesture().exclusively(before: TapGesture()).onEnded { event in
                    guard enabled else { return }
                    switch event { case .first: onLongClick(); case .second: onClick() }
                }).modifier(AppGestureKeys(activate: onClick, alternate: onLongClick))
                    .accessibilityAddTraits(.isButton).accessibilityAction { if enabled { onClick() } }
                    .accessibilityAction(named: Text(onLongClickLabel)) { if enabled { onLongClick() } }
            } else {
                Button(action: onClick) { face }.buttonStyle(AppPress(foreground: selected ? .onPrimaryContainer : .onSurfaceVariant))
            }
        }.disabled(!enabled)
            .accessibilityElement(children: .combine).accessibilityAddTraits(selected ? .isSelected : [])
    }
}
#Preview { KitPreview { HStack { AppChip("EPUB", selected: false, count: 14) {}; AppChip("CBZ", selected: true, count: 20) {} }; AppChip("Disabled", selected: false, enabled: false) {} } }
