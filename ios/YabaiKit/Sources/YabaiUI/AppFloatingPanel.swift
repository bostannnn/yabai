import SwiftUI

public enum AppFloatingPanelPlacement: CaseIterable, Sendable { case start, end, topEnd }
public enum AppFloatingPanelMode: Sendable { case edgePanel, anchoredCard, bottomSheet }
public enum AppFloatingPanelAlignment: Sendable { case bottomCenter, centerStart, centerEnd, topEnd }
/// A pure compatibility input for the Android placement tests; it never classifies an iPhone.
public enum AppFloatingPanelWindowWidth: CaseIterable, Sendable { case compact, medium, expanded }
public struct AppFloatingPanelLayout: Equatable, Hashable, Sendable {
    public let mode: AppFloatingPanelMode; public let alignment: AppFloatingPanelAlignment
    public let width: CGFloat?; public let fillHeight: Bool
}
public func resolveAppFloatingPanelLayout(placement: AppFloatingPanelPlacement, windowWidth: AppFloatingPanelWindowWidth, width: CGFloat) -> AppFloatingPanelLayout {
    if windowWidth == .compact { return .init(mode: .bottomSheet, alignment: .bottomCenter, width: nil, fillHeight: false) }
    switch placement {
    case .start: return .init(mode: .edgePanel, alignment: .centerStart, width: width, fillHeight: true)
    case .end: return .init(mode: .edgePanel, alignment: .centerEnd, width: width, fillHeight: true)
    case .topEnd: return .init(mode: .anchoredCard, alignment: .topEnd, width: width, fillHeight: false)
    }
}
/// Phone orientation depends on the container, never the device or a width class.
public func resolveAppFloatingPanelLayout(container: CGSize) -> AppFloatingPanelLayout {
    container.width > container.height
        ? .init(mode: .edgePanel, alignment: .centerEnd, width: 360, fillHeight: true)
        : .init(mode: .bottomSheet, alignment: .bottomCenter, width: nil, fillHeight: false)
}
public func appFloatingPanelFrame(container: CGSize, contentHeight: CGFloat, topBarInset: CGFloat = 0, maxHeight: CGFloat? = nil, windowHeight: CGFloat? = nil, expanded: Bool = false) -> CGRect {
    let layout = resolveAppFloatingPanelLayout(container: container)
    let available = max(0, container.height - topBarInset)
    if layout.mode == .edgePanel {
        let width = min(container.width, layout.width ?? container.width)
        let height = min(available, maxHeight ?? available)
        return CGRect(x: container.width - width, y: topBarInset, width: width, height: height)
    }
    let height = min(max(0, contentHeight), available, (windowHeight ?? container.height) * (expanded ? 1 : 0.7), maxHeight ?? .infinity)
    return CGRect(x: 0, y: container.height - height, width: container.width, height: height)
}
public enum AppFloatingPanelDefaults {
    public static let margin: CGFloat = 12
    public static let scrimAlphaDark = AppSheetMetrics.dim
    public static let scrimAlphaLight = AppSheetMetrics.dim
    public static let handleWidth: CGFloat = 38
    public static let handleHeight: CGFloat = 4
    public static func width(_ placement: AppFloatingPanelPlacement) -> CGFloat { placement == .start ? 360 : AppLayout.sheetWidth }
}
/// Inline adapter for reader and translation content. The modal frame and
/// gesture handling are identical to the native presentation adapter.
public struct AppFloatingPanel<Content: View>: View {
    let visible: Bool
    let placement: AppFloatingPanelPlacement
    let width: CGFloat
    let onDismissRequest: () -> Void
    let title: String?
    let subtitle: String?
    let onBack: (() -> Void)?
    let topBarInset: CGFloat
    let maxHeight: CGFloat?
    let windowHeight: CGFloat?
    let testTag: String?
    let showsScrim: Bool
    let height: AppSheetHeight
    let content: Content

    public init(visible: Bool, placement: AppFloatingPanelPlacement = .end, width: CGFloat = 360, title: String? = nil, subtitle: String? = nil,
                onBack: (() -> Void)? = nil, onDismissRequest: @escaping () -> Void, topBarInset: CGFloat = 0,
                maxHeight: CGFloat? = nil, windowHeight: CGFloat? = nil, showsScrim: Bool = true, testTag: String? = nil,
                height: AppSheetHeight = .reader, @ViewBuilder content: () -> Content) {
        self.windowHeight = windowHeight; self.showsScrim = showsScrim; self.visible = visible
        self.placement = placement; self.width = width; self.title = title; self.subtitle = subtitle; self.onBack = onBack
        self.onDismissRequest = onDismissRequest; self.topBarInset = topBarInset; self.maxHeight = maxHeight
        self.testTag = testTag; self.height = height; self.content = content()
    }

    public var body: some View {
        AppSheetSurface(visible: visible, height: height, placement: placement, width: width,
                        topInset: topBarInset, windowHeight: windowHeight, maxHeight: maxHeight,
                        showsScrim: showsScrim, reader: true, identifier: testTag, dismiss: onDismissRequest) {
            if let title {
                AppPanelHeader(title, subtitle: subtitle, onBack: onBack, onClose: onDismissRequest,
                               closeIdentifier: testTag.map { $0 + "-close" })
                ViewThatFits(in: .vertical) {
                    content.frame(maxWidth: .infinity, alignment: .leading)
                    ScrollView { content.frame(maxWidth: .infinity, alignment: .leading) }.appSheetScrollContent()
                }
            } else {
                content
            }
        }
    }
}

public func appFloatingPanelExpanded(current: Bool, translation: CGFloat) -> Bool {
    translation < -48 ? true : translation > 48 ? false : current
}
