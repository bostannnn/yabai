import SwiftUI

/// The geometry, scrim and drag belong to the same presentation. The surface
/// extends under the home indicator while its content stays in the safe area.
struct AppSheetMetrics: Equatable {
    static let dim = 0.22
    static let headerReach: CGFloat = 80
    static let radius: CGFloat = 34
    static let resize = Animation.timingCurve(0.18, 0.8, 0.18, 1, duration: 0.19)
    let side: Bool
    let width: CGFloat
    let bottom: CGFloat
    let minimum: CGFloat
    let maximum: CGFloat
    let full: CGFloat
    let fitExpansion: Bool

    func edge(for placement: AppFloatingPanelPlacement) -> Edge {
        side ? (placement == .start ? .leading : .trailing) : .bottom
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
struct AppSheetSize: Layout {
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

    /// Side panels have no detents. A pull away from the edge meets resistance.
    mutating func trackSide(_ distance: CGFloat) {
        fromHeader = true
        translation = distance
        offset = distance < 0 ? distance * 0.12 : distance
    }

    func leavesSide(width: CGFloat, velocity: CGFloat) -> Bool {
        velocity > 620 || (offset > width * 0.33 && velocity > -200)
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
