import SwiftUI

/// Kit card rather than a system alert: the guideline requires arbitrary forms/lists and pill actions.
public struct AppDialogCard<Content: View, Actions: View, Leading: View>: View {
    @Environment(\.appTheme) private var theme
    let title: String; let subtitle: String?; let content: Content; let actions: Actions; let leading: Leading
    public init(_ title: String, subtitle: String? = nil, @ViewBuilder content: () -> Content = { EmptyView() },
                @ViewBuilder leading: () -> Leading = { EmptyView() }, @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        self.title = title; self.subtitle = subtitle; self.leading = leading(); self.content = content(); self.actions = actions()
    }
    public var body: some View {
        AppPanel(color: .surfaceContainerHigh, radius: DesignTokens.Radius.radiusSheet) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: AppLayout.gridGap) {
                    if Leading.self != EmptyView.self { leading.frame(width: AppLayout.dialogLeadingSize, height: AppLayout.dialogLeadingSize) }
                    VStack(alignment: .leading, spacing: AppLayout.smallGap) {
                        Text(title).appTextStyle(AppTypography.dialogTitle).accessibilityAddTraits(.isHeader)
                        if let subtitle { Text(subtitle).appTextStyle(AppTypography.chip).foregroundStyle(theme.colors[.onSurfaceVariant].color) }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                if Content.self != EmptyView.self {
                    ViewThatFits(in: .vertical) {
                        content.fixedSize(horizontal: false, vertical: true)
                        ScrollView { content.frame(maxWidth: .infinity, alignment: .leading) }.scrollBounceBehavior(.basedOnSize)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                        .appTextStyle(DesignTokens.Typography.bodyMedium).foregroundStyle(theme.colors[.onSurfaceVariant].color)
                        .padding(.top, AppLayout.gridGap)
                }
                if Actions.self != EmptyView.self {
                    HStack(spacing: AppLayout.actionGap) { Spacer(minLength: 0); actions }.padding(.top, AppLayout.dialogInset)
                }
            }.padding(AppLayout.dialogInset)
        }.frame(maxWidth: DesignTokens.Spacing.dialogWidth)
    }
}
public struct AppDialogConfirmButton: View {
    let text: String; let enabled: Bool; let destructive: Bool; let onClick: () -> Void
    public init(_ text: String, enabled: Bool = true, destructive: Bool = false, onClick: @escaping () -> Void) {
        self.text = text; self.enabled = enabled; self.destructive = destructive; self.onClick = onClick
    }
    public var body: some View { AppButton(text, enabled: enabled, kind: destructive ? .destructive : .filled, height: AppLayout.dialogButtonHeight, horizontalPadding: AppLayout.inset, textStyle: AppTypography.dialogAction, action: onClick) }
}
public struct AppDialogDismissButton: View {
    let text: String; let enabled: Bool; let onClick: () -> Void
    public init(_ text: String, enabled: Bool = true, onClick: @escaping () -> Void) { self.text = text; self.enabled = enabled; self.onClick = onClick }
    public var body: some View { AppButton(text, enabled: enabled, kind: .tonal, height: AppLayout.dialogButtonHeight, horizontalPadding: AppLayout.inset, textStyle: AppTypography.dialogAction, action: onClick) }
}
public struct AppListDialog<Header: View, Content: View, Actions: View>: View {
    let title: String; let header: Header; let content: Content; let actions: Actions
    public init(_ title: String, @ViewBuilder content: () -> Content,
                @ViewBuilder header: () -> Header = { EmptyView() }, @ViewBuilder actions: () -> Actions) {
        self.title = title; self.header = header(); self.content = content(); self.actions = actions()
    }
    public var body: some View {
        AppPanel(color: .surfaceContainerHigh, radius: DesignTokens.Radius.radiusSheet) {
            VStack(alignment: .leading, spacing: AppLayout.gridGap) {
                Text(title).appTextStyle(AppTypography.dialogTitle).accessibilityAddTraits(.isHeader)
                header
            }.padding([.top, .horizontal], AppLayout.dialogInset)
            ScrollView { LazyVStack(alignment: .leading, spacing: 0) { content }.padding(.vertical, AppLayout.headingGap) }
                .frame(minHeight: AppLayout.dialogListMinHeight, maxHeight: AppLayout.dialogListMaxHeight)
            HStack(spacing: AppLayout.actionGap) { Spacer(minLength: 0); actions }.padding(AppLayout.dialogInset)
        }.frame(maxWidth: DesignTokens.Spacing.dialogWidth)
    }
}
public struct AppDialog<Dialog: View>: ViewModifier {
    @Binding var isPresented: Bool
    @Environment(\.appTheme) private var theme
    let dismissOnOutside: Bool; let dialog: () -> Dialog
    public init(isPresented: Binding<Bool>, dismissOnOutside: Bool = true, @ViewBuilder content: @escaping () -> Dialog) {
        _isPresented = isPresented; self.dismissOnOutside = dismissOnOutside; dialog = content
    }
    public func body(content: Content) -> some View {
        #if os(iOS)
        content.fullScreenCover(isPresented: $isPresented) {
            AppDialogHost(onDismiss: { isPresented = false }, dismissOnOutside: dismissOnOutside, content: dialog)
                .presentationBackground(theme.colors[.scrim].color.opacity(0))
        }
        #else
        content.sheet(isPresented: $isPresented) {
            AppDialogHost(onDismiss: { isPresented = false }, dismissOnOutside: dismissOnOutside, content: dialog)
                .presentationBackground(theme.colors[.scrim].color.opacity(0))
        }
        #endif
    }
}
/// A system-owned modal presentation isolates focus and gestures from the underlying screen.
public struct AppDialogHost<Content: View>: View {
    @Environment(\.appTheme) private var theme
    let onDismiss: () -> Void
    let dismissOnOutside: Bool
    let content: Content
    public init(onDismiss: @escaping () -> Void, dismissOnOutside: Bool = true, @ViewBuilder content: () -> Content) {
        self.onDismiss = onDismiss; self.dismissOnOutside = dismissOnOutside; self.content = content()
    }
    public var body: some View {
        ZStack {
            theme.colors[.scrim].color.opacity(theme.dialogScrimAlpha).ignoresSafeArea().contentShape(Rectangle())
                .onTapGesture { if dismissOnOutside { onDismiss() } }.accessibilityHidden(true)
            content.padding(AppLayout.dialogInset).accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape, onDismiss)
        }
        #if os(macOS)
        .onExitCommand(perform: onDismiss)
        #endif
    }
}

public extension View {
    /// Present a kit dialog in a system modal host.
    func appDialog<Dialog: View>(isPresented: Binding<Bool>, dismissOnOutside: Bool = true,
                                @ViewBuilder content: @escaping () -> Dialog) -> some View {
        modifier(AppDialog(isPresented: isPresented, dismissOnOutside: dismissOnOutside, content: content))
    }
}
#Preview { KitPreview { AppDialogCard("Remove from library?") { Text("This clears local reading state.") } actions: { AppDialogDismissButton("Cancel") {}; AppDialogConfirmButton("Remove", destructive: true) {} } } }
