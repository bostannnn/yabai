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
    public static let slideDistance: CGFloat = 28
    public static let scrimAlphaDark = 0.45
    public static let scrimAlphaLight = 0.32
    public static let handleWidth: CGFloat = 32
    public static let handleHeight: CGFloat = 4
    public static func width(_ placement: AppFloatingPanelPlacement) -> CGFloat { placement == .start ? 360 : AppLayout.sheetWidth }
}
private struct ExpandingReaderPanelKey: EnvironmentKey { static let defaultValue = false }
public extension View {
    func appFloatingPanelExpandsToFullHeight(_ enabled: Bool = true) -> some View { environment(\.expandingReaderPanel, enabled) }
}
extension EnvironmentValues {
    var expandingReaderPanel: Bool { get { self[ExpandingReaderPanelKey.self] } set { self[ExpandingReaderPanelKey.self] = newValue } }
}
public struct AppFloatingPanel<Content: View>: View {
    @Environment(\.expandingReaderPanel) private var expandable
    @State private var expanded = false
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let visible: Bool; let placement: AppFloatingPanelPlacement; let onDismissRequest: () -> Void
    let title: String?; let subtitle: String?; let onBack: (() -> Void)?
    let topBarInset: CGFloat; let maxHeight: CGFloat?; let glass: Bool; let containerColor: AppColorToken; let scrimColor: Color?; let testTag: String?
    let content: Content
    let showsScrim: Bool
    let windowHeight: CGFloat?
    public init(visible: Bool, placement: AppFloatingPanelPlacement = .end, title: String? = nil, subtitle: String? = nil,
                onBack: (() -> Void)? = nil, onDismissRequest: @escaping () -> Void, topBarInset: CGFloat = 0,
                maxHeight: CGFloat? = nil, glass: Bool = true, containerColor: AppColorToken = .surfaceRaised,
                scrimColor: Color? = nil, windowHeight: CGFloat? = nil, showsScrim: Bool = true, testTag: String? = nil, @ViewBuilder content: () -> Content) {
        self.windowHeight = windowHeight; self.showsScrim = showsScrim; self.visible = visible; self.placement = placement; self.title = title; self.subtitle = subtitle; self.onBack = onBack
        self.onDismissRequest = onDismissRequest; self.topBarInset = topBarInset; self.maxHeight = maxHeight
        self.glass = glass; self.containerColor = containerColor; self.scrimColor = scrimColor; self.testTag = testTag; self.content = content()
    }
    public var body: some View {
        GeometryReader { proxy in
            let layout = resolveAppFloatingPanelLayout(container: proxy.size)
            let bottom = layout.mode == .bottomSheet
            ZStack(alignment: .topLeading) {
                if showsScrim { AppFloatingPanelScrim(visible: visible, color: scrimColor, onDismissRequest: onDismissRequest) }
                PhoneFloatingPanelLayout(container: proxy.size, topBarInset: expanded && expandable && bottom ? 0 : topBarInset, maxHeight: expanded && expandable && bottom ? nil : maxHeight, windowHeight: windowHeight, expanded: expanded && expandable && bottom) {
                    if visible {
                        panel(bottom: bottom)
                            .transition(reduceMotion ? .opacity : appFloatingPanelTransition(bottom: bottom))
                            .accessibilityElement(children: .contain)
                            .accessibilityIdentifier(testTag ?? "AppFloatingPanel")
                            // Reader panels share a scrim with the chrome. They still own focus.
                            .accessibilityAddTraits(.isModal)
                            .onKeyPress(.escape) { onDismissRequest(); return .handled }
                    }
                }
            }.environment(\.layoutDirection, .leftToRight) // Right edge is physical on the iPhone.
                .animation(reduceMotion ? nil : AppMotion.effects, value: visible)
        }.onChange(of: visible) { _, value in if !value { expanded = false } }.accessibilityAction(.escape) { if visible { onDismissRequest() } }
            #if os(macOS)
            .onExitCommand { if visible { onDismissRequest() } }
            #endif
    }
    @Environment(\.layoutDirection) private var direction
    private func panel(bottom: Bool) -> some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: DesignTokens.Radius.radiusSheet,
            bottomLeadingRadius: bottom ? 0 : DesignTokens.Radius.radiusContainer,
            bottomTrailingRadius: bottom ? 0 : DesignTokens.Radius.radiusContainer, topTrailingRadius: DesignTokens.Radius.radiusSheet)
        return VStack(spacing: 0) {
            if bottom {
                let handle = Capsule().fill(theme.colors[.outline].color)
                    .frame(width: AppFloatingPanelDefaults.handleWidth, height: AppFloatingPanelDefaults.handleHeight)
                    .padding(.top, 10).padding(.bottom, 2)
                if expandable {
                    handle.frame(maxWidth: .infinity, minHeight: AppLayout.menuItemHeight)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            withAnimation(reduceMotion ? nil : AppMotion.spatial) { expanded.toggle() }
                        }
                        .gesture(DragGesture().onEnded { value in
                            withAnimation(reduceMotion ? nil : AppMotion.spatial) {
                                expanded = appFloatingPanelExpanded(current: expanded, translation: value.translation.height)
                            }
                        })
                        .focusable()
                        .onKeyPress(keys: [.return, .space], phases: .down) { _ in expanded.toggle(); return .handled }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(expanded ? "Collapse panel" : "Expand panel")
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { expanded.toggle() }
                } else { handle.accessibilityHidden(true) }
            }
            if let title {
                AppPanelHeader(title, subtitle: subtitle, onBack: onBack, onClose: onDismissRequest, closeIdentifier: testTag.map { $0 + "-close" })
                ViewThatFits(in: .vertical) {
                    content.frame(maxWidth: .infinity, alignment: .leading)
                    ScrollView { content.frame(maxWidth: .infinity, alignment: .leading) }
                }
            } else {
                // Reader content owns its header and scrolls only the rows below it.
                content
            }
        }.frame(maxHeight: bottom ? nil : .infinity, alignment: .top).environment(\.layoutDirection, direction).contentShape(shape).onTapGesture {}
            .background(theme.colors[containerColor].color.opacity(glass ? 0 : 1), in: shape)
            .modifier(FloatingPanelSurface(shape: shape, glass: glass, container: containerColor))
            .clipShape(shape)
    }
}
private struct FloatingPanelSurface<S: Shape>: ViewModifier {
    let shape: S; let glass: Bool; let container: AppColorToken
    @Environment(\.appTheme) private var theme
    func body(content: Content) -> some View {
        if glass { content.appGlass(in: shape, container: container) }
        else { content.overlay { shape.stroke(theme.colors[.outlineVariant].color.opacity(0.28), lineWidth: AppLayout.hairline) } }
    }
}
public struct AppFloatingPanelScrim: View {
    @Environment(\.appTheme) private var theme
    let visible: Bool; let color: Color?; let onDismissRequest: () -> Void
    public init(visible: Bool, color: Color? = nil, onDismissRequest: @escaping () -> Void) { self.visible = visible; self.color = color; self.onDismissRequest = onDismissRequest }
    public var body: some View {
        if visible { (color ?? theme.colors[.scrim].color.opacity(theme.dialogScrimAlpha))
            .contentShape(Rectangle()).onTapGesture(perform: onDismissRequest).accessibilityHidden(true).transition(.opacity) }
    }
}

/// Measures the same panel it places, then proposes its capped height.
private struct PhoneFloatingPanelLayout: Layout {
    let container: CGSize; let topBarInset: CGFloat; let maxHeight: CGFloat?; let windowHeight: CGFloat?; var expanded = false
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { container }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let panel = subviews.first else { return }
        let width = min(container.width, resolveAppFloatingPanelLayout(container: container).width ?? container.width)
        let natural = panel.sizeThatFits(.init(width: width, height: nil))
        let frame = appFloatingPanelFrame(container: container, contentHeight: expanded ? container.height : natural.height, topBarInset: topBarInset, maxHeight: maxHeight, windowHeight: windowHeight, expanded: expanded)
        panel.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: .init(frame.size))
    }
}

// A GeometryEffect receives the panel's laid-out size, never the full host slot.
struct FloatingPanelOffset: GeometryEffect {
    var progress: CGFloat
    let bottom: Bool
    var animatableData: CGFloat { get { progress } set { progress = newValue } }
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: bottom ? 0 : AppFloatingPanelDefaults.slideDistance * progress,
            y: bottom ? floor(size.height / 3) * progress : 0))
    }
}
func appFloatingPanelTransition(bottom: Bool) -> AnyTransition {
    .modifier(active: FloatingPanelOffset(progress: 1, bottom: bottom), identity: FloatingPanelOffset(progress: 0, bottom: bottom))
        .animation(AppMotion.spatial)
        .combined(with: .opacity.animation(AppMotion.effects))
}

public func appFloatingPanelExpanded(current: Bool, translation: CGFloat) -> Bool {
    translation < -48 ? true : translation > 48 ? false : current
}
