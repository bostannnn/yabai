import SwiftUI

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

/// Where the panel stands, for the presentation that moves it. Reading it never draws the sheet again.
@MainActor final class AppSheetPlace {
    var panel: CGRect = .zero
    var offset: CGFloat = 0
    var velocity: CGFloat = 0
    var side = false
    var towardsEdge: CGFloat = 1
    #if os(iOS)
    let stage = AppSheetStage()
    #endif
    var zooms = false
    var way: CGFloat { max(0, (side ? panel.width : panel.height) - offset) }

    func turned(side: Bool) {
        self.side = side
        #if os(iOS)
        stage.stop()
        #endif
    }
}

struct AppSheetSurface<Body: View>: View {
    @Environment(\.loopSheetOrigin) private var origin
    @Environment(\.layoutDirection) private var direction
    @Environment(\.appBookSheet) private var book
    @State private var covered = AppSheetBackdrop()
    @Environment(\.loopColors) private var colors
    @Environment(\.appTheme) private var theme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduced
    // A panel may be inserted already open. Give its transition a closed first state.
    #if os(iOS)
    @State private var appeared = false
    #else
    private let appeared = true
    #endif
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
    var backdrop: AppSheetBackdrop?
    var backdropID: UUID?
    /// Set by a presentation that brings the laid out panel in from its edge itself.
    var place: AppSheetPlace?
    let dismiss: () -> Void
    @ViewBuilder let content: () -> Body

    private var towardsEdge: CGFloat {
        (placement == .start) == (direction == .rightToLeft) ? 1 : -1
    }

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
            let shown = visible && (place != nil || appeared)
            let alignment: Alignment = !metrics.side ? .bottom : placement == .topEnd ? .topTrailing : placement == .start ? .leading : .trailing
            // The window-sized backdrop stays mounted. Only the panel participates
            // in the bottom/side transition or responds to the grabber.
            let distance = metrics.side ? metrics.width : (panelFrame.height > 0 ? panelFrame.height : metrics.maximum)
            let depth = AppSheetMotion.depth(offset: drag.offset, height: distance)
            let zoom = bookZoom(metrics, in: proxy.frame(in: .global))
            LoopColors.rgb(0x080713)
                .opacity(shown && showsScrim && backdrop == nil ? AppSheetMetrics.dim * depth : 0)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: requestDismiss)
                .allowsHitTesting(visible && showsScrim)
                .accessibilityHidden(true)
                .frame(width: proxy.size.width, height: proxy.size.height + metrics.bottom)
                .overlay(alignment: alignment) {
                    if let zoom {
                        // Lay out the book once while the transparent host mounts.
                        // Building it on insertion consumes the first frames of the zoom.
                        panel(metrics)
                            .scaleEffect(visible ? 1 : zoom.scale, anchor: zoom.anchor)
                            .opacity(visible ? 1 : 0)
                            .disabled(!visible)
                            .allowsHitTesting(visible)
                            .accessibilityHidden(!visible)
                    } else if place != nil {
                        panel(metrics)
                            .environment(\.sheetArrival, reduced ? nil : SheetArrival(side: metrics.side, visible: visible))
                            .disabled(!visible)
                            .allowsHitTesting(visible)
                            .accessibilityHidden(!visible)
                    } else if shown {
                        panel(metrics)
                            .padding(.top, metrics.side ? topInset : 0)
                            .transition(reduced ? .opacity : .move(edge: metrics.edge(for: placement)))
                    }
                }
            .animation(visibilityAnimation(zoom: zoom != nil), value: shown)
            .animation(reduced ? nil : AppSheetMetrics.resize, value: height)
            .onChange(of: depth) { _, value in
                if let backdropID, drag.fromHeader != nil, !dismissing { backdrop?.follow(backdropID, depth: value) }
            }
            .onChange(of: zoom != nil, initial: true) { _, zooms in place?.zooms = zooms }
            .onChange(of: towardsEdge, initial: true) { _, value in place?.towardsEdge = value }
            .onChange(of: metrics.side, initial: true) { _, side in
                if drag.fromHeader != nil { settle(expanded) }
                if let place, place.side != side { place.turned(side: side) }
                if let backdropID { backdrop?.turn(backdropID, side: side) }
            }
        }
        #if os(iOS)
        .onAppear { if place == nil { appeared = true } }
        #endif
        .onChange(of: place != nil && !book && !reduced, initial: true) { _, moves in
            covered.allowsMovement = moves
            if !moves { covered.restrain() }
        }
        .onChange(of: visible) { if visible { reset() } }
        .onChange(of: height) { reset() }
        #if os(macOS)
        .onExitCommand { if visible { requestDismiss() } }
        #endif
    }

    private func visibilityAnimation(zoom: Bool) -> Animation? {
        if zoom {
            return visible ? .timingCurve(0.35, 0, 0.2, 1, duration: 0.32) : AppSheetMetrics.resize
        }
        guard place == nil else { return nil }
        if reduced { return .linear(duration: AppSheetMotion.fade) }
        return (visible ? AppSheetMotion.arrive : AppSheetMotion.leave).animation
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
        .environment(\.appSheetBackdrop, covered)
        .environment(\.appBookSheet, false)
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
        #if os(iOS)
        .overlay {
            AppSheetShade(backdrop: covered, place: place, side: metrics.side)
                .allowsHitTesting(false).accessibilityHidden(true)
        }
        #endif
        .overlay {
            shape.strokeBorder(depth.edge, lineWidth: 1)
                .overlay {
                    if !depth.flat {
                        shape.inset(by: 1).strokeBorder(depth.highlight, lineWidth: 1)
                            .mask(alignment: .top) { Rectangle().frame(height: 2) }
                    }
                }.allowsHitTesting(false)
        }
        .contentShape(shape)
        .offset(x: metrics.side ? towardsEdge * drag.offset : 0, y: metrics.side ? 0 : drag.offset)
        .onPreferenceChange(SheetScrollTop.self) { atTop = $0 }
        .onPreferenceChange(SheetDismissDisabled.self) { dismissDisabled = $0 }
        .onChange(of: dismissDisabled) { _, disabled in
            if disabled && drag.fromHeader != nil { settle(expanded) }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { panelFrame = $0; place?.panel = $0 }
        #if os(iOS)
        .gesture(SheetPanGesture(
            enabled: !dismissDisabled,
            sideDirection: metrics.side ? towardsEdge : 0,
            headerBottom: panelFrame.minY + AppSheetMetrics.headerReach,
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
        place?.offset = 0
        place?.velocity = 0
    }

    private func settle(_ open: Bool) {
        withAnimation(reduced ? nil : AppSheetMotion.settle.animation) {
            expanded = open
            drag = AppSheetDrag()
        }
        place?.offset = 0
        if let backdropID { backdrop?.settle(backdropID) }
    }

    private func track(_ distance: CGFloat, start: CGFloat, scrollAtTop: Bool?, metrics: AppSheetMetrics) -> Bool {
        guard !dismissDisabled, !dismissing else { return false }
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            if metrics.side { return drag.trackSide(distance) }
            drag.track(distance, header: start - panelFrame.minY <= AppSheetMetrics.headerReach,
                       atTop: scrollAtTop ?? atTop, collapse: expanded ? panelFrame.height - metrics.maximum : 0)
        }
        return drag.fromHeader == true || drag.offset != 0
    }

    private func release(velocity: CGFloat, metrics: AppSheetMetrics) {
        guard drag.fromHeader != nil else { return }
        let outcome: AppSheetDrag.Release
        if metrics.side {
            outcome = !dismissDisabled && drag.leavesSide(width: metrics.width, velocity: velocity) ? .dismiss : .settle(expanded)
        } else {
            outcome = drag.release(expandable: expandable(metrics), expanded: expanded,
                                   predicted: drag.translation + velocity * 0.2, velocity: velocity,
                                   disabled: dismissDisabled)
        }
        switch outcome {
        case .settle(let open):
            settle(open)
        case .dismiss:
            dismissing = true
            place?.offset = drag.offset
            place?.velocity = velocity
            dismiss()
        }
    }
}
