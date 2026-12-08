import SwiftUI

/// project/layout.md, “The iPhone”: four distinct presentation policies.
public enum AppSheetHeight: Sendable { case full, halfToFull, half, content }

public struct AppSheet<Body: View, PrimaryAction: View>: ViewModifier {
    @Binding var isPresented: Bool
    let title: String?; let subtitle: String?; let height: AppSheetHeight
    let onBack: (() -> Void)?; let headerActions: AnyView?
    let onDismiss: (() -> Void)?; let sheetContent: () -> Body; let primaryAction: () -> PrimaryAction
    public init(isPresented: Binding<Bool>, title: String?, subtitle: String? = nil, height: AppSheetHeight = .full, onBack: (() -> Void)? = nil, headerActions: AnyView? = nil,
                onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> Body,
                @ViewBuilder primaryAction: @escaping () -> PrimaryAction = { EmptyView() }) {
        _isPresented = isPresented; self.title = title; self.subtitle = subtitle; self.height = height
        self.onBack = onBack; self.headerActions = headerActions
        self.onDismiss = onDismiss; sheetContent = content; self.primaryAction = primaryAction
    }
    public func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented, onDismiss: onDismiss) {
            AppSheetLayout(title: title, subtitle: subtitle, height: height, onBack: onBack, headerActions: headerActions, content: sheetContent, primaryAction: primaryAction)
        }
    }
}
public struct AppSheetLayout<Content: View, PrimaryAction: View>: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appTheme) private var theme
    let title: String?; let subtitle: String?; let height: AppSheetHeight
    let onBack: (() -> Void)?; let headerActions: AnyView?
    let content: Content; let primaryAction: PrimaryAction
    @State private var selectedDetent: PresentationDetent = .medium
    @State private var measuredHeight: CGFloat = AppLayout.rowHeight
    public init(title: String?, subtitle: String? = nil, height: AppSheetHeight = .full, onBack: (() -> Void)? = nil, headerActions: AnyView? = nil,
                @ViewBuilder content: () -> Content, @ViewBuilder primaryAction: () -> PrimaryAction = { EmptyView() }) {
        self.title = title; self.subtitle = subtitle; self.height = height; self.content = content(); self.primaryAction = primaryAction(); self.onBack = onBack; self.headerActions = headerActions
        _selectedDetent = State(initialValue: height == .full ? .large : height == .content ? .height(AppLayout.rowHeight) : .medium)
    }
    private var detents: Set<PresentationDetent> {
        switch height { case .full: [.large]; case .halfToFull: [.medium, .large]; case .half: [.medium]; case .content: [.height(measuredHeight)] }
    }
    private var header: some View { AppPanelHeader(title, subtitle: subtitle, onBack: onBack, onClose: { dismiss() }) { headerActions } }
    public var body: some View {
        VStack(spacing: 0) {
            header
            if height == .content { content.fixedSize(horizontal: false, vertical: true) }
            else { ScrollView { content.frame(maxWidth: .infinity, alignment: .leading) } }
            if PrimaryAction.self != EmptyView.self {
                primaryAction.environment(\.appButtonFullWidth, true).frame(maxWidth: .infinity).padding(AppLayout.inset)
            }
        }.fixedSize(horizontal: false, vertical: height == .content).background {
            if height == .content {
                GeometryReader { proxy in
                    theme.colors[.surface].color.onAppear { measuredHeight = max(AppLayout.rowHeight, proxy.size.height) }
                        .onChange(of: proxy.size.height) { _, value in measuredHeight = max(AppLayout.rowHeight, value) }
                }
            }
        }
        .presentationDetents(detents, selection: $selectedDetent)
        .presentationDragIndicator(.visible)
        .presentationBackground(theme.colors[.surface].color)
        .presentationCornerRadius(DesignTokens.Radius.radiusSheet)
        .onChange(of: measuredHeight) { _, value in if height == .content { selectedDetent = .height(value) } }
        .onAppear { selectedDetent = height == .full ? .large : height == .content ? .height(measuredHeight) : .medium }
    }
}
public extension View {
    func appSheet<Body: View, Action: View>(isPresented: Binding<Bool>, title: String?, subtitle: String? = nil,
                                           height: AppSheetHeight = .full, onBack: (() -> Void)? = nil, headerActions: AnyView? = nil, onDismiss: (() -> Void)? = nil,
                                           @ViewBuilder content: @escaping () -> Body,
                                           @ViewBuilder primaryAction: @escaping () -> Action = { EmptyView() }) -> some View {
        modifier(AppSheet(isPresented: isPresented, title: title, subtitle: subtitle, height: height, onBack: onBack, headerActions: headerActions,
                          onDismiss: onDismiss, content: content, primaryAction: primaryAction))
    }
}
#Preview { KitPreview { AppSheetLayout(title: "Filters", height: .content) { AppSheetLabel("Format"); AppChip("EPUB", selected: true) {} } primaryAction: { AppButton("Show 14 books") {} } } }
