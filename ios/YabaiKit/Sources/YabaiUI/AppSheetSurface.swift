import SwiftUI

/// The geometry, scrim and drag belong to the same presentation. The surface
/// extends under the home indicator while its content stays in the safe area.
struct AppSheetMetrics: Equatable {
    static let dim = 0.22
    static let radius: CGFloat = 34
    static let animation = Animation.timingCurve(0.18, 0.8, 0.18, 1, duration: 0.19)
    let side: Bool
    let width: CGFloat
    let bottom: CGFloat
    let minimum: CGFloat
    let maximum: CGFloat
    let full: CGFloat
    let fitExpansion: Bool

    static func backdropOpacity(nested: Bool, offset: CGFloat, height: CGFloat) -> Double {
        nested ? 0 : dim * (1 - min(1, max(0, offset) / max(1, height)))
    }

    func offset(for placement: AppFloatingPanelPlacement) -> CGSize {
        side ? CGSize(width: placement == .start ? -12 : 12, height: 0) : CGSize(width: 0, height: 12)
    }

    func height(fitting natural: CGFloat) -> CGFloat {
        min(maximum, max(minimum, natural))
    }

    // Resize from the top while keeping the bottom and its safe area fixed.
    // Interpolate the remaining distance on release, not the whole detent.
    func liveHeight(fitting natural: CGFloat, expansion: CGFloat, lift: CGFloat) -> CGFloat {
        let rest = height(fitting: natural)
        let ceiling = fitExpansion ? min(full, natural) : full
        return min(ceiling, max(rest, rest + (ceiling - rest) * expansion + lift))
    }

    init(size: CGSize, safe: EdgeInsets, height: AppSheetHeight, expanded: Bool, topInset: CGFloat,
         width: CGFloat, windowHeight: CGFloat?, maxHeight: CGFloat?, placement: AppFloatingPanelPlacement = .end) {
        fitExpansion = height == .contentToFull
        let fullHeight = windowHeight ?? size.height + safe.top + safe.bottom
        side = size.width > fullHeight || size.width >= 650
        self.width = side ? min(size.width, width) : size.width
        // A keyboard already reduces the proposal. Don't expand behind it.
        bottom = side || safe.bottom > 80 ? 0 : safe.bottom
        let available = max(0, size.height + bottom - (side ? topInset : 0))
        full = min(available, fullHeight * 0.92)
        if side {
            minimum = placement == .topEnd ? 0 : available
            maximum = available
            return
        }
        let half = min(full, fullHeight / 2)
        switch height {
        case .full:
            minimum = full; maximum = full
        case .half, .halfToFull:
            minimum = expanded ? full : half; maximum = minimum
        case .content, .contentToFull:
            minimum = expanded ? full : 0
            maximum = expanded || height == .content ? full : half
        case .reader:
            minimum = 0
            maximum = min(full, maxHeight ?? fullHeight * 0.70)
        case .settings:
            minimum = min(full, fullHeight * 0.42)
            maximum = min(full, fullHeight * 0.61)
        case .contents:
            minimum = min(full, fullHeight * 0.73)
            maximum = minimum
        }
    }
}

/// A min/max frame accepts the parent's entire proposal. Measure the stack
/// at the ceiling first so short menus and settings pages hug their contents.
private struct AppSheetSize: Layout {
    let metrics: AppSheetMetrics
    var expansion: CGFloat
    var lift: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(expansion, lift) }
        set { expansion = newValue.first; lift = newValue.second }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ceiling = CGSize(width: metrics.width, height: metrics.fitExpansion && !metrics.side ? metrics.full : metrics.maximum)
        guard let stack = subviews.first else { return ceiling }
        let natural = metrics.minimum == metrics.maximum ? metrics.minimum : stack.sizeThatFits(ProposedViewSize(ceiling)).height
        if metrics.side { return CGSize(width: metrics.width, height: metrics.height(fitting: natural)) }
        let height = metrics.liveHeight(fitting: natural, expansion: expansion, lift: lift)
        return CGSize(width: metrics.width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }
}

private struct SheetScrollTop: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

private struct SheetScrollObserver: ViewModifier {
    @State private var atTop = true
    func body(content: Content) -> some View {
        content.onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top <= 0 }
            action: { _, value in atTop = value }
            .preference(key: SheetScrollTop.self, value: atTop)
    }
}

private struct SheetDismissDisabled: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

package extension View {
    /// Custom grabber and backdrop gestures must respect a modal validation in progress.
    func appSheetDismissDisabled(_ disabled: Bool) -> some View {
        preference(key: SheetDismissDisabled.self, value: disabled)
    }

    /// A vertical scroll view yields a downward drag to its sheet only at the top.
    func appSheetScrollContent() -> some View { modifier(SheetScrollObserver()) }
}

package struct AppSheetDrag {
    package private(set) var offset: CGFloat = 0
    private var previous: CGFloat = 0
    private(set) var fromHeader: Bool?
    private(set) var translation: CGFloat = 0

    private var collapseDistance: CGFloat = 0

    mutating func track(_ distance: CGFloat, header: Bool, atTop: Bool, collapse: CGFloat = 0) {
        if fromHeader == nil {
            fromHeader = header
            // Freeze the initial distance. The measured height changes under the finger.
            if header { collapseDistance = max(0, collapse) }
        }
        if fromHeader == true {
            translation = distance
            offset = max(0, distance - collapseDistance)
        } else {
            update(translation: distance, atTop: atTop)
        }
    }

    func lift(expandable: Bool, expanded: Bool) -> CGFloat {
        guard fromHeader == true else { return 0 }
        if expandable { return expanded ? -min(collapseDistance, max(0, translation)) : -min(0, translation) }
        // Give a fitted menu a little resistance when pulled above its resting height.
        let up = max(0, -translation)
        return 18 * up / (up + 90)
    }

    enum Release: Equatable { case settle(Bool), dismiss }

    func release(expandable: Bool, expanded: Bool, predicted: CGFloat, velocity: CGFloat, disabled: Bool) -> Release {
        guard !disabled else { return .settle(expanded) }
        guard fromHeader == true else {
            return shouldDismiss(velocity: velocity) ? .dismiss : .settle(expanded)
        }
        // Only the part of the pull beyond the resting height can dismiss.
        // An upward reversal back into the expansion range cancels that intent.
        if offset > 0 && predicted >= collapseDistance &&
            (offset > 64 || velocity > 1_200 || predicted - collapseDistance > 140) {
            return .dismiss
        }
        return .settle(expandable && (expanded ? predicted < 48 : predicted < -48))
    }

    package init() {}

    package mutating func update(translation: CGFloat, atTop: Bool) {
        let delta = translation - previous
        previous = translation
        if atTop || offset > 0 { offset = max(0, offset + delta) }
    }

    package func shouldDismiss(velocity: CGFloat) -> Bool {
        offset > 96 || (offset > 0 && velocity > 1_200)
    }
}

extension EnvironmentValues {
    // Additional native presentations dim only the preceding opaque surface.
    // The first sheet already dims the rest of the window.
    @Entry var dimParentSheet: Binding<Bool>? = nil
}

struct AppSheetSurface<Body: View>: View {
    @Environment(\.loopSheetOrigin) private var origin
    @Environment(\.dimParentSheet) private var dimParent
    @State private var nested = false
    @Environment(\.loopColors) private var colors
    @Environment(\.appTheme) private var theme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var drag = AppSheetDrag()
    @State private var dismissing = false
    @State private var dismissDisabled = false
    @State private var panelFrame: CGRect = .zero
    @State private var atTop = false
    @State private var expanded = false
    let visible: Bool
    let height: AppSheetHeight
    var placement: AppFloatingPanelPlacement = .end
    var width: CGFloat = 430
    var topInset: CGFloat = 0
    var windowHeight: CGFloat?
    var maxHeight: CGFloat?
    var showsScrim = true
    var reader = false
    var identifier: String?
    var windowBackdrop: AppSheetBackdrop?
    var backdropID: UUID?
    let dismiss: () -> Void
    @ViewBuilder let content: () -> Body

    private func expandable(_ metrics: AppSheetMetrics) -> Bool {
        guard !metrics.side, metrics.full > metrics.maximum else { return false }
        return height == .halfToFull || height == .contents || (height == .contentToFull && panelFrame.height + 0.5 >= metrics.maximum)
    }
    private func requestDismiss() {
        if !dismissDisabled { dismiss() }
    }
    var body: some View {
        GeometryReader { proxy in
            let metrics = AppSheetMetrics(size: proxy.size, safe: proxy.safeAreaInsets, height: height,
                expanded: false, topInset: topInset, width: width, windowHeight: windowHeight, maxHeight: maxHeight, placement: placement)
            let alignment: Alignment = !metrics.side ? .bottom : placement == .topEnd ? .topTrailing : placement == .start ? .leading : .trailing
            // The window-sized backdrop stays mounted. Only the panel participates
            // in the bottom/side transition or responds to the grabber.
            let opacity = AppSheetMetrics.backdropOpacity(nested: dimParent != nil,
                offset: drag.offset, height: metrics.maximum)
            LoopColors.rgb(0x080713)
                .opacity(visible && showsScrim && windowBackdrop == nil ? opacity : 0)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: requestDismiss)
                .allowsHitTesting(visible && showsScrim)
                .accessibilityHidden(true)
                .frame(width: proxy.size.width, height: proxy.size.height + metrics.bottom)
                .overlay(alignment: alignment) {
                    if let zoom = bookZoom(metrics, in: proxy.frame(in: .global)) {
                        // Lay out the book once while the transparent host mounts.
                        // Building it on insertion consumes the first frames of the zoom.
                        panel(metrics)
                            .scaleEffect(visible ? 1 : zoom.scale, anchor: zoom.anchor)
                            .opacity(visible ? 1 : 0)
                            .disabled(!visible)
                            .allowsHitTesting(visible)
                            .accessibilityHidden(!visible)
                    } else if visible {
                        panel(metrics)
                            .padding(.top, metrics.side ? topInset : 0)
                            .transition(reduced ? .opacity : .offset(metrics.offset(for: placement)).combined(with: .opacity))
                    }
                }
            .onChange(of: opacity) { _, value in
                if let backdropID { windowBackdrop?.track(backdropID, opacity: value) }
            }
            .animation(visibilityAnimation(metrics), value: visible)
            .animation(reduced ? nil : AppSheetMetrics.animation, value: height)
        }
        .onChange(of: visible && showsScrim, initial: true) { _, dim in dimParent?.wrappedValue = dim }
        .onDisappear { if visible && showsScrim { dimParent?.wrappedValue = false } }
        .onChange(of: visible) { if visible { reset() } }
        .onChange(of: height) { reset() }
        #if os(macOS)
        .onExitCommand { if visible { requestDismiss() } }
        #endif
    }

    private func visibilityAnimation(_ metrics: AppSheetMetrics) -> Animation? {
        guard !reduced else { return nil }
        // A cover travels much farther than the standard sheet's short offset.
        // Ease into that travel and keep the standard brisk dismissal.
        if visible, !metrics.side, origin?.frame != nil {
            return .timingCurve(0.35, 0, 0.2, 1, duration: 0.32)
        }
        return AppSheetMetrics.animation
    }

    private func bookZoom(_ metrics: AppSheetMetrics, in bounds: CGRect) -> (scale: CGFloat, anchor: UnitPoint)? {
        // A native presentation zoom transforms the backdrop as well. Animate
        // only the foreground, anchored at the selected cover, in either direction.
        if !reduced, !metrics.side, let cover = origin?.frame, bounds.intersects(cover),
           metrics.width > 0, metrics.full > 0 {
            let top = bounds.maxY + metrics.bottom - metrics.full
            let anchor = UnitPoint(x: (cover.midX - bounds.minX) / metrics.width,
                                   y: (cover.midY - top) / metrics.full)
            return (min(1, cover.width / metrics.width), anchor)
        }
        return nil
    }

    private func panel(_ metrics: AppSheetMetrics) -> some View {
        let depth = LoopSurfaceDepth(colors: colors, oled: theme.id == .oled, increasedContrast: contrast == .increased,
                                     readerPhone: reader && !metrics.side)
        let radius = AppSheetMetrics.radius
        let shape = UnevenRoundedRectangle(topLeadingRadius: radius, bottomLeadingRadius: metrics.side ? radius : 0,
            bottomTrailingRadius: metrics.side ? radius : 0, topTrailingRadius: radius, style: .circular)
        return AppSheetSize(metrics: metrics, expansion: expanded ? 1 : 0,
                            lift: drag.lift(expandable: expandable(metrics), expanded: expanded)) {
            VStack(spacing: 0) {
                if !metrics.side {
                    Capsule().fill(depth.handle)
                        .frame(width: 38, height: 4).padding(.top, 9)
                        .accessibilityHidden(true)
                }
                content()
            }
            .padding(.bottom, metrics.bottom)
            .frame(width: metrics.width)
        }
        .foregroundStyle(colors.onBackground)
        .environment(\.dimParentSheet, $nested)
        .environment(\.loopSheetOrigin, nil)
        .environment(\.loopSheet, true)
        .environment(\.loopOverReadingArt, false)
        .environment(\.loopMastButton, false)
        .clipShape(shape)
        .background {
            // Only the opaque silhouette casts a shadow. Scrolling text and
            // cover images never become part of the shadow's source.
            LoopPanelFill().clipShape(shape)
                .shadow(color: depth.shadow, radius: depth.radius, y: depth.offset)
                .allowsHitTesting(false)
        }
        .overlay {
            shape.strokeBorder(depth.edge, lineWidth: 1)
                .overlay {
                    if !depth.flat {
                        shape.inset(by: 1).strokeBorder(depth.highlight, lineWidth: 1)
                            .mask(alignment: .top) { Rectangle().frame(height: 2) }
                    }
                }.allowsHitTesting(false)
        }
        .overlay {
            shape.fill(LoopColors.rgb(0x080713)).opacity(nested ? AppSheetMetrics.dim : 0)
                .animation(reduced ? nil : AppSheetMetrics.animation, value: nested)
                .allowsHitTesting(false)
        }
        .contentShape(shape)
        .offset(y: metrics.side ? 0 : drag.offset)
        .onPreferenceChange(SheetScrollTop.self) { atTop = $0 }
        .onPreferenceChange(SheetDismissDisabled.self) { dismissDisabled = $0 }
        .onChange(of: dismissDisabled) { _, disabled in
            if disabled && drag.fromHeader != nil { settle(expanded) }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { panelFrame = $0 }
        #if os(iOS)
        .gesture(SheetPanGesture(
            enabled: !metrics.side && !dismissDisabled,
            changed: { track($0, start: $1, scrollAtTop: $2, metrics: metrics) },
            ended: { velocity in release(velocity: velocity, metrics: metrics) },
            cancelled: { if !dismissing && drag.fromHeader != nil { settle(expanded) } }
        ))
        #endif
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier ?? "AppSheet")
        .accessibilityAddTraits(.isModal)
        .accessibilityActions {
            if expandable(metrics) {
                Button(expanded ? "Collapse panel" : "Expand panel") { settle(!expanded) }
            }
        }
        .accessibilityAction(.escape, requestDismiss)
        .onKeyPress(.escape) { requestDismiss(); return .handled }
    }

    private func reset() {
        expanded = false
        drag = AppSheetDrag()
        dismissing = false
    }

    private func settle(_ open: Bool) {
        withAnimation(reduced ? nil : .smooth(duration: 0.30)) {
            expanded = open
            drag = AppSheetDrag()
        }
    }

    private func track(_ distance: CGFloat, start: CGFloat, scrollAtTop: Bool?, metrics: AppSheetMetrics) {
        guard !dismissDisabled, !dismissing else { return }
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            drag.track(distance, header: start - panelFrame.minY <= 80,
                       atTop: scrollAtTop ?? atTop, collapse: expanded ? panelFrame.height - metrics.maximum : 0)
        }
    }

    private func release(velocity: CGFloat, metrics: AppSheetMetrics) {
        guard drag.fromHeader != nil else { return }
        switch drag.release(expandable: expandable(metrics), expanded: expanded,
                            predicted: drag.translation + velocity * 0.2, velocity: velocity,
                            disabled: dismissDisabled) {
        case .settle(let open):
            settle(open)
        case .dismiss:
            dismissing = true
            dismiss()
        }
    }
}
