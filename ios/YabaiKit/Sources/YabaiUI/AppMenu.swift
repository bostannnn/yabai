import SwiftUI

extension View {
    func kitMenuPopover<Ground: View, Rows: View>(isPresented: Binding<Bool>, background: Ground,
                                    width: CGFloat? = nil, onDismiss: (() -> Void)? = nil,
                                    @ViewBuilder rows: @escaping () -> Rows) -> some View {
        popover(isPresented: isPresented, arrowEdge: .top) {
            KitMenuContent(width: width, rows: rows())
            .presentationCompactAdaptation(.popover)
            .presentationBackground { background }
            .onDisappear { onDismiss?() }
        }
    }
}

struct KitMenuContent<Rows: View>: View {
    let width: CGFloat?
    let rows: Rows
    @State private var more = false

    var body: some View {
        ViewThatFits(in: .vertical) {
            rows.fixedSize(horizontal: false, vertical: true)
            ScrollView { rows }
                .scrollIndicatorsFlash(onAppear: true)
                .onScrollGeometryChange(for: Bool.self) {
                    $0.contentOffset.y + $0.containerSize.height < $0.contentSize.height - 1
                } action: { _, below in more = below }
                // A menu cut off between two rows looks complete. The last one fades while there are more under it.
                .mask {
                    VStack(spacing: .zero) {
                        Rectangle()
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                            .frame(height: more ? AppLayout.iconTouchSize : .zero)
                    }
                }
        }
        .frame(idealWidth: width, maxWidth: width)
        .fixedSize(horizontal: width == nil, vertical: false)
    }
}

/// Anchored kit popover: custom rows keep the specified dimensions and allow switches to stay open.
public struct AppMenu<Label: View, Content: View>: View {
    @Binding var expanded: Bool
    @Environment(\.loopColors) private var colors
    let label: Label
    let content: Content
    let onDismiss: (() -> Void)?

    public init(expanded: Binding<Bool>, onDismiss: (() -> Void)? = nil,
                @ViewBuilder label: () -> Label, @ViewBuilder content: () -> Content) {
        _expanded = expanded
        self.onDismiss = onDismiss
        self.label = label()
        self.content = content()
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: .zero) { content }
            .padding(.vertical, AppLayout.headingGap)
            .fixedSize(horizontal: false, vertical: true)
    }

    public var body: some View {
        label.kitMenuPopover(isPresented: $expanded, background: colors.raised,
                             width: AppLayout.menuWidth, onDismiss: onDismiss) { rows }
    }
}
public struct AppMenuPanel<Content: View>: View {
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View {
        AppPanel(color: .surfaceContainerHigh, radius: DesignTokens.Radius.radiusControl) {
            VStack(alignment: .leading, spacing: 0) { content }.padding(.vertical, AppLayout.headingGap)
        }.frame(maxWidth: AppLayout.menuWidth)
    }
}
public struct AppMenuItem: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.appTheme) private var theme
    let text: String; let supporting: String?; let leadingIcon: AppIcons?; let trailingIcon: AppIcons?
    let enabled: Bool; let destructive: Bool; let onClick: () -> Void
    public init(_ text: String, supporting: String? = nil, leadingIcon: AppIcons? = nil, trailingIcon: AppIcons? = nil,
                enabled: Bool = true, destructive: Bool = false, onClick: @escaping () -> Void) {
        self.text = text; self.supporting = supporting; self.leadingIcon = leadingIcon; self.trailingIcon = trailingIcon
        self.enabled = enabled; self.destructive = destructive; self.onClick = onClick
    }
    public var body: some View {
        Button(action: onClick) {
            HStack(spacing: AppLayout.gridGap) {
                if let leadingIcon {
                    AppIcon(leadingIcon, size: 20).foregroundStyle(destructive ? colors.danger : colors.action)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(text).loopText(LoopType.body.adjusted(weight: 650))
                    if let supporting { Text(supporting).appTextStyle(DesignTokens.Typography.bodySmall).foregroundStyle(theme.colors[.onSurfaceVariant].color) }
                }.frame(maxWidth: .infinity, alignment: .leading)
                if let trailingIcon { AppIcon(trailingIcon, size: 18).foregroundStyle(colors.muted) }
            }.fixedSize(horizontal: false, vertical: true).padding(.vertical, AppLayout.smallGap)
                .padding(.horizontal, AppLayout.menuInset)
                .frame(minHeight: supporting == nil ? max(52, AppLayout.menuItemHeight) : AppLayout.menuSupportingHeight)
                .contentShape(Rectangle()).foregroundStyle(theme.colors[destructive ? .error : .onSurface].color)
        }.buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : AppLayout.disabledAlpha)
    }
}
public struct AppMenuHeading: View {
    @Environment(\.appTheme) private var theme
    let text: String
    public init(_ text: String) { self.text = text }
    public var body: some View {
        Text(text).appTextStyle(DesignTokens.Typography.menuHeading).foregroundStyle(theme.colors[.onSurfaceVariant].color)
            .lineLimit(1).padding(.horizontal, AppLayout.menuInset).padding(.top, AppLayout.controlInset).padding(.bottom, AppLayout.smallGap)
            .accessibilityAddTraits(.isHeader)
    }
}
public struct AppMenuChoiceItem: View {
    @Environment(\.loopColors) private var loop
    @Environment(\.appTheme) private var theme
    let text: String; let selected: Bool; let enabled: Bool; let onClick: () -> Void
    public init(_ text: String, selected: Bool, enabled: Bool = true, onClick: @escaping () -> Void) {
        self.text = text; self.selected = selected; self.enabled = enabled; self.onClick = onClick
    }
    public var body: some View {
        Button(action: onClick) {
            HStack(spacing: AppLayout.headingGap) {
                AppIcon(.Check, size: AppLayout.smallIcon).foregroundStyle(loop.action)
                    .opacity(selected ? 1 : 0).frame(width: AppLayout.fieldIcon)
                Text(text).appTextStyle(DesignTokens.Typography.bodyMedium.adjusted(weight: selected ? AppWeight.strong : AppWeight.supporting))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }.padding(.horizontal, AppLayout.menuInset).frame(minHeight: AppLayout.menuItemHeight).contentShape(Rectangle())
                .foregroundStyle(theme.colors[.onSurface].color)
        }.buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : AppLayout.disabledAlpha).accessibilityAddTraits(selected ? .isSelected : [])
    }
}
public struct AppMenuSwitchItem: View {
    @Binding var checked: Bool
    let text: String; let enabled: Bool
    public init(_ text: String, checked: Binding<Bool>, enabled: Bool = true) { self.text = text; _checked = checked; self.enabled = enabled }
    public var body: some View {
        Button { checked.toggle() } label: {
            HStack(spacing: AppLayout.gridGap) {
                Text(text).appTextStyle(DesignTokens.Typography.bodyMedium).frame(maxWidth: .infinity, alignment: .leading)
                AppSwitch(checked: checked, label: text, enabled: enabled, onCheckedChange: nil)
            }.padding(.horizontal, AppLayout.menuInset).frame(minHeight: AppLayout.menuItemHeight).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(!enabled).accessibilityLabel(text).accessibilityValue(checked ? "On" : "Off")
    }
}
#Preview { KitPreview { AppMenuPanel { AppMenuHeading("Sort by"); AppMenuChoiceItem("Last read", selected: true) {}; AppMenuItem("List", supporting: "You pick the books", leadingIcon: .Checklist) {}; AppMenuSwitchItem("Fade read books", checked: .constant(true)) } } }
