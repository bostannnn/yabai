import SwiftUI

/// Content-to-full fits short lists, opens longer ones at half height, and allows expansion.
public enum AppSheetHeight: Sendable { case full, halfToFull, half, content, contentToFull }

public struct AppSheet<Body: View, PrimaryAction: View>: ViewModifier {
    @Binding var isPresented: Bool
    @State private var compactLimit: CGFloat = .infinity
    let title: String?; let subtitle: String?; let height: AppSheetHeight
    let scrollsContent: Bool
    let onBack: (() -> Void)?; let headerActions: AnyView?; let headerContent: AnyView?
    let onDismiss: (() -> Void)?; let sheetContent: () -> Body; let primaryAction: () -> PrimaryAction
    public init(isPresented: Binding<Bool>, title: String?, subtitle: String? = nil, height: AppSheetHeight = .full, scrollsContent: Bool = true, onBack: (() -> Void)? = nil, headerActions: AnyView? = nil, headerContent: AnyView? = nil,
                onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> Body,
                @ViewBuilder primaryAction: @escaping () -> PrimaryAction = { EmptyView() }) {
        _isPresented = isPresented; self.title = title; self.subtitle = subtitle; self.height = height
        self.scrollsContent = scrollsContent; self.onBack = onBack; self.headerActions = headerActions; self.headerContent = headerContent
        self.onDismiss = onDismiss; sheetContent = content; self.primaryAction = primaryAction
    }
    func layout(trailingPanel: Bool = false) -> AppSheetLayout<Body, PrimaryAction> {
        var result = AppSheetLayout(title: title, subtitle: subtitle, height: height, scrollsContent: scrollsContent,
                                    onBack: onBack, headerActions: headerActions, headerContent: headerContent,
                                    content: sheetContent, primaryAction: primaryAction)
        result.trailingPanel = trailingPanel
        result.compactLimit = compactLimit
        return result
    }
    public func body(content: Content) -> some View {
        content.onGeometryChange(for: CGFloat.self) { proxy in
            height == .contentToFull ? proxy.size.height / 2 : .infinity
        } action: { limit in
            if height == .contentToFull { compactLimit = limit }
        }
        .sheet(isPresented: $isPresented, onDismiss: onDismiss) {
            layout().overlay { AppToastHost() }.modifier(LoopSheetZoom())
        }
    }
}
public struct AppSheetLayout<Content: View, PrimaryAction: View>: View {
    @Environment(\.appCoverColors) private var coverColors
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appTheme) private var theme
    let title: String?; let subtitle: String?; let height: AppSheetHeight
    let scrollsContent: Bool
    let onBack: (() -> Void)?; let headerActions: AnyView?; let headerContent: AnyView?
    @Environment(\.loopSheet) private var loopSheet
    fileprivate var trailingPanel = false
    fileprivate var compactLimit: CGFloat = .infinity
    @Environment(\.loopColors) private var loopColors
    private var canvas: Color {
        loopSheet ? loopColors.background : (coverColors?.tintStart ?? theme.colors[.surface]).color
    }
    let content: Content; let primaryAction: PrimaryAction
    @State private var selectedDetent: PresentationDetent = .medium
    @State private var contentHeight: CGFloat = AppLayout.rowHeight
    @State private var headerHeight: CGFloat = 0
    @State private var actionHeight: CGFloat = 0
    private var measuredHeight: CGFloat { max(AppLayout.rowHeight, headerHeight + contentHeight + actionHeight) }
    public init(title: String?, subtitle: String? = nil, height: AppSheetHeight = .full, scrollsContent: Bool = true, onBack: (() -> Void)? = nil, headerActions: AnyView? = nil, headerContent: AnyView? = nil,
                @ViewBuilder content: () -> Content, @ViewBuilder primaryAction: () -> PrimaryAction = { EmptyView() }) {
        self.title = title; self.subtitle = subtitle; self.height = height; self.content = content(); self.primaryAction = primaryAction(); self.scrollsContent = scrollsContent; self.onBack = onBack; self.headerActions = headerActions; self.headerContent = headerContent
        _selectedDetent = State(initialValue: height == .full ? .large : height == .content ? .height(AppLayout.rowHeight) : .medium)
    }
    private var initialDetent: PresentationDetent {
        switch height {
        case .full: .large
        case .half, .halfToFull: .medium
        case .content: .height(measuredHeight)
        case .contentToFull:
            headerHeight > 0 && measuredHeight < compactLimit ? .height(measuredHeight) : .medium
        }
    }
    private var detents: Set<PresentationDetent> {
        height == .contentToFull || height == .halfToFull ? [initialDetent, .large] : [initialDetent]
    }
    @ViewBuilder private var header: some View {
        if let headerContent {
            headerContent
        } else {
            // The presenting bar can use dark ink over bright cover art. A Loop
            // sheet has its own canvas and must resolve its title and close icon there.
            AppPanelHeader(title, subtitle: subtitle, onBack: onBack, onClose: { dismiss() },
                           contentColor: loopSheet ? loopColors.onBackground : coverColors?.content.color) {
                headerActions
            }
        }
    }
    private var panel: some View {
        VStack(spacing: 0) {
            header.fixedSize(horizontal: false, vertical: height == .content)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
                .layoutPriority(height == .content ? 1 : 0)
            if height == .content {
                // Measure the full body independently of the viewport, so a small initial detent
                // can grow. The parent proposal caps this scroll view while the header/footer stay put.
                ScrollView {
                    content.frame(maxWidth: .infinity)
                        .fixedSize(horizontal: false, vertical: true)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
                }.frame(idealHeight: contentHeight, maxHeight: contentHeight)
            }
            else if scrollsContent {
                ScrollView {
                    content.frame(maxWidth: .infinity, alignment: .leading)
                        .onGeometryChange(for: CGFloat.self) { height == .contentToFull ? $0.size.height : 0 }
                        action: { measured in
                            if height == .contentToFull { contentHeight = measured }
                        }
                }
            }
            else { content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading) }
            if PrimaryAction.self != EmptyView.self {
                primaryAction.environment(\.appButtonFullWidth, true).frame(maxWidth: .infinity)
                    .padding(.horizontal, loopSheet ? LoopControlType.inset : AppLayout.inset)
                    .padding(.vertical, loopSheet ? 13 : AppLayout.inset)
                    .fixedSize(horizontal: false, vertical: height == .content)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { actionHeight = $0 }
                    .layoutPriority(height == .content ? 1 : 0)
            }
        }.background { if height == .content || loopSheet { canvas } }
    }
    public var body: some View {
        if trailingPanel {
            panel
        } else {
            nativeSheet
        }
    }
    private var nativeSheet: some View {
        panel.presentationDetents(detents, selection: $selectedDetent)
        .presentationDragIndicator(.visible)
        .presentationBackground(canvas)
        .presentationCornerRadius(loopSheet ? 34 : DesignTokens.Radius.radiusSheet)
        .onChange(of: height) { _, _ in selectedDetent = initialDetent }
        .onChange(of: initialDetent) { _, value in
            if height == .contentToFull && selectedDetent == .large { return }
            selectedDetent = value
        }
        .onAppear { selectedDetent = initialDetent }
    }
}
public extension View {
    func appSheet<Body: View, Action: View>(isPresented: Binding<Bool>, title: String?, subtitle: String? = nil,
                                           height: AppSheetHeight = .full, scrollsContent: Bool = true, onBack: (() -> Void)? = nil, headerActions: AnyView? = nil, headerContent: AnyView? = nil, onDismiss: (() -> Void)? = nil,
                                           @ViewBuilder content: @escaping () -> Body,
                                           @ViewBuilder primaryAction: @escaping () -> Action = { EmptyView() }) -> some View {
        modifier(AppSheet(isPresented: isPresented, title: title, subtitle: subtitle, height: height, scrollsContent: scrollsContent, onBack: onBack, headerActions: headerActions, headerContent: headerContent,
                          onDismiss: onDismiss, content: content, primaryAction: primaryAction))
    }
}
#Preview { KitPreview { AppSheetLayout(title: "Filters", height: .content) { AppSheetLabel("Format"); AppChip("EPUB", selected: true) {} } primaryAction: { AppButton("Show 14 books") {} } } }
