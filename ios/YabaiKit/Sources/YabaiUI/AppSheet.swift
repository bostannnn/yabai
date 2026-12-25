import SwiftUI

/// Content-to-full fits short lists, opens longer ones at half height, and allows expansion.
public enum AppSheetHeight: Sendable { case full, halfToFull, half, content, contentToFull, reader, contents, settings }

public struct AppSheet<Body: View, PrimaryAction: View>: ViewModifier {
    @Binding var isPresented: Bool
    let title: String?; let subtitle: String?; let height: AppSheetHeight
    let scrollsContent: Bool
    var width: CGFloat = 430
    let onBack: (() -> Void)?; let headerActions: AnyView?; let headerContent: AnyView?
    let onDismiss: (() -> Void)?; let sheetContent: () -> Body; let primaryAction: () -> PrimaryAction
    public init(isPresented: Binding<Bool>, title: String?, subtitle: String? = nil, height: AppSheetHeight = .full, scrollsContent: Bool = true, onBack: (() -> Void)? = nil, headerActions: AnyView? = nil, headerContent: AnyView? = nil,
                onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> Body,
                @ViewBuilder primaryAction: @escaping () -> PrimaryAction = { EmptyView() }) {
        _isPresented = isPresented; self.title = title; self.subtitle = subtitle; self.height = height
        self.scrollsContent = scrollsContent; self.onBack = onBack; self.headerActions = headerActions; self.headerContent = headerContent
        self.onDismiss = onDismiss; sheetContent = content; self.primaryAction = primaryAction
    }
    public func body(content: Content) -> some View {
        content.modifier(AppSheetPresentation(isPresented: $isPresented, height: height, width: width,
            onDismiss: onDismiss) {
            AppSheetLayout(title: title, subtitle: subtitle, height: height, scrollsContent: scrollsContent,
                onBack: onBack, headerActions: headerActions, headerContent: headerContent,
                content: sheetContent, primaryAction: primaryAction)
        })
    }
}

/// A transparent native presenter supplies routing, keyboard handling and focus
/// isolation. Only the shared surface animates, including nested presentations.
package struct AppSheetPresentation<Panel: View>: ViewModifier {
    @Binding var isPresented: Bool
    @Environment(\.loopSheetOrigin) private var origin
    @Environment(\.appSheetBackdrop) private var backdrop
    @Environment(\.dimParentSheet) private var parent
    #if os(iOS)
    @Environment(\.appStatusBarHidden) private var statusBarHidden
    #endif
    @State private var backdropID = UUID()
    @State private var mounted = false
    @State private var showing = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    let height: AppSheetHeight
    let width: CGFloat
    let onDismiss: (() -> Void)?
    let panel: () -> Panel

    package init(isPresented: Binding<Bool>, height: AppSheetHeight, width: CGFloat = 430,
                 onDismiss: (() -> Void)? = nil, @ViewBuilder panel: @escaping () -> Panel) {
        _isPresented = isPresented
        self.height = height
        self.width = width
        self.onDismiss = onDismiss
        self.panel = panel
    }

    private func mount(_ value: Bool) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { mounted = value }
    }

    private var windowBackdrop: AppSheetBackdrop? {
        #if os(iOS)
        parent == nil ? backdrop : nil
        #else
        nil
        #endif
    }

    private func dismissed() {
        windowBackdrop?.hide(backdropID)
        showing = false
        if isPresented { isPresented = false }
        onDismiss?()
    }

    private var presented: some View {
        AppSheetSurface(visible: showing, height: height, width: width,
                        windowBackdrop: windowBackdrop, backdropID: backdropID, dismiss: { isPresented = false }) {
            panel().environment(\.appSheetPresentation, $isPresented)
        }
        .overlay { AppToastHost() }
        .presentationBackground(.clear)
        .background {
            #if os(iOS)
            if origin != nil {
                // SwiftUI's onAppear runs before the transparent fullScreenCover
                // finishes moving. Keep it empty until the cover anchor and the
                // panel share window coordinates, including under Reduce Motion.
                SheetWindowReady { showing = isPresented }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            } else {
                Color.clear.onAppear { showing = isPresented }
            }
            #else
            Color.clear.onAppear { showing = isPresented }
            #endif
        }
        .onDisappear { windowBackdrop?.hide(backdropID) }
        #if os(iOS)
        .statusBarHidden(statusBarHidden)
        #endif
    }

    package func body(content: Content) -> some View {
        #if os(iOS)
        content.fullScreenCover(isPresented: $mounted, onDismiss: dismissed) { presented }
            .transaction(value: mounted) { transaction in
                transaction.animation = nil
                transaction.disablesAnimations = true
            }
            .onChange(of: isPresented, initial: true) { _, open in
                if open {
                    windowBackdrop?.show(backdropID)
                    if mounted { showing = true } else { mount(true) }
                } else if mounted {
                    windowBackdrop?.hide(backdropID)
                    if reduced { mount(false) }
                    else {
                        withAnimation(AppSheetMetrics.animation, completionCriteria: .removed) {
                            showing = false
                        } completion: { if !isPresented { mount(false) } }
                    }
                }
            }
        #else
        content.sheet(isPresented: $isPresented, onDismiss: onDismiss) { presented.frame(minWidth: 380, minHeight: 440) }
        #endif
    }
}

#if os(iOS)
private struct SheetWindowReady: UIViewControllerRepresentable {
    let ready: () -> Void

    func makeUIViewController(context: Context) -> Observer { Observer() }
    func updateUIViewController(_ observer: Observer, context: Context) { observer.ready = ready }

    final class Observer: UIViewController {
        var ready: (() -> Void)?
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            ready?()
        }
    }
}
#endif

extension EnvironmentValues {
    @Entry package var appSheetPresentation: Binding<Bool>? = nil
    /// A reader without its bars keeps the status bar away under a presented sheet too.
    @Entry package var appStatusBarHidden = false
}

public struct AppSheetLayout<Content: View, PrimaryAction: View>: View {
    @Environment(\.appSheetPresentation) private var presentation
    @Environment(\.dismiss) private var dismiss
    let title: String?; let subtitle: String?; let height: AppSheetHeight
    let scrollsContent: Bool
    let onBack: (() -> Void)?; let headerActions: AnyView?; let headerContent: AnyView?
    let content: Content; let primaryAction: PrimaryAction
    @State private var contentHeight: CGFloat = AppLayout.rowHeight
    public init(title: String?, subtitle: String? = nil, height: AppSheetHeight = .full, scrollsContent: Bool = true, onBack: (() -> Void)? = nil, headerActions: AnyView? = nil, headerContent: AnyView? = nil,
                @ViewBuilder content: () -> Content, @ViewBuilder primaryAction: () -> PrimaryAction = { EmptyView() }) {
        self.title = title; self.subtitle = subtitle; self.height = height; self.content = content(); self.primaryAction = primaryAction(); self.scrollsContent = scrollsContent; self.onBack = onBack; self.headerActions = headerActions; self.headerContent = headerContent
    }
    public var body: some View {
        VStack(spacing: 0) {
            if let headerContent { headerContent }
            else {
                AppPanelHeader(title, subtitle: subtitle, onBack: onBack,
                               onClose: { if let presentation { presentation.wrappedValue = false } else { dismiss() } }) { headerActions }
                    .fixedSize(horizontal: false, vertical: true)
            }
            if height == .content || scrollsContent {
                let fit = height == .content || height == .contentToFull
                ScrollView {
                    content.frame(maxWidth: .infinity, alignment: .leading)
                        .onGeometryChange(for: CGFloat.self) { fit ? $0.size.height : 0 }
                        action: { if fit { contentHeight = $0 } }
                }
                .appSheetScrollContent()
                .scrollBounceBehavior(.basedOnSize)
                .frame(idealHeight: fit ? contentHeight : nil, maxHeight: fit ? contentHeight : .infinity)
            } else {
                content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            if PrimaryAction.self != EmptyView.self {
                primaryAction.environment(\.appButtonFullWidth, true).frame(maxWidth: .infinity)
                    .padding(.horizontal, LoopControlType.inset).padding(.vertical, 13)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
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
