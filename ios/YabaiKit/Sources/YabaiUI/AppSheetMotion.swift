import SwiftUI

/// How a sheet comes in from its edge and what the page behind it does, in numbers.
/// Android's `SheetMotion` and `SheetStepBack` hold the same values.
struct AppSheetMotion: Equatable {
    struct Spring: Equatable {
        let stiffness: CGFloat
        let damping: CGFloat

        init(stiffness: CGFloat, ratio: CGFloat) {
            self.stiffness = stiffness
            damping = 2 * ratio * sqrt(stiffness)
        }

        var animation: Animation { .interpolatingSpring(mass: 1, stiffness: stiffness, damping: damping) }

        /// When a critically damped spring has covered `share` of its way.
        func time(covering share: CGFloat, velocity: CGFloat = 0) -> CGFloat {
            let omega = sqrt(stiffness)
            var low: CGFloat = 0, high: CGFloat = 3
            for _ in 0..<24 {
                let t = (low + high) / 2
                // x(t) = (1 + (omega - v) t) e^(-omega t) is the way that is left.
                let left = (1 + (omega - velocity) * t) * exp(-omega * t)
                if left > 1 - share { low = t } else { high = t }
            }
            return high
        }
    }

    static let arrive = Spring(stiffness: 112, ratio: 0.94)
    static let leave = Spring(stiffness: 125, ratio: 1)
    /// `.smooth(duration: 0.30)`, the way a released sheet settles, as a spring.
    static let settle = Spring(stiffness: pow(2 * .pi / 0.30, 2), ratio: 1)
    static let fade: TimeInterval = 0.16
    static let phoneCorner: CGFloat = 46
    static let wideCorner: CGFloat = 30

    let side: Bool

    /// The page steps back towards its own middle under a sheet from the bottom, towards the rail under one from the side.
    /// Its top edge comes to rest under the status bar: the edge of a page that stopped higher would cut through the clock.
    func page(depth: CGFloat, size: CGSize, statusBar: CGFloat = 0) -> CATransform3D {
        let scale = 1 - depth * (side ? 0.045 : 0.075)
        // A layer scales about its middle. Bring the leading edge back for a side sheet.
        let x = side ? -(1 - scale) * size.width / 2 : 0
        let y = side ? 0 : max(4, statusBar - size.height * 0.0375) * depth
        return CATransform3DScale(CATransform3DMakeTranslation(x, y, 0), scale, scale, 1)
    }

    /// Scale about the middle of the visible panel, even in a full-window presentation.
    func coveredSheet(depth: CGFloat, centerFromHost: CGPoint = .zero) -> CATransform3D {
        let shrink = depth * (side ? 0.03 : 0.06)
        let x = centerFromHost.x * shrink - (side ? 46 * depth : 0)
        let y = centerFromHost.y * shrink - (side ? 0 : 16 * depth)
        return CATransform3DScale(CATransform3DMakeTranslation(x, y, 0), 1 - shrink, 1 - shrink, 1)
    }

    static func depth(offset: CGFloat, height: CGFloat) -> CGFloat {
        1 - min(1, max(0, offset) / max(1, height))
    }

    var blockDelay: CGSize { side ? CGSize(width: 74, height: 0) : CGSize(width: 0, height: 76) }

    /// The corners are round before the edge is far enough from the glass to show a square one.
    static func corner(depth: CGFloat) -> CGFloat { min(1, max(0, depth) * 4) }
}

struct SheetArrival: Equatable {
    let side: Bool
    let visible: Bool
}

extension EnvironmentValues {
    @Entry var sheetArrival: SheetArrival? = nil
}

/// Only the first presentation changes from waiting to visible. A new page in an
/// already open sheet starts at rest. The header never participates in this effect.
struct SheetFollowingBlock: ViewModifier {
    @Environment(\.sheetArrival) private var arrival

    func body(content: Content) -> some View {
        let waiting = arrival?.visible == false
        let delay = waiting ? AppSheetMotion(side: arrival?.side == true).blockDelay : .zero
        // The system's own offset and opacity: a modifier with a body of its own works out every frame on the main thread.
        content.offset(delay).opacity(waiting ? 0 : 1)
            .animation(waiting ? nil : AppSheetMotion.arrive.animation, value: waiting)
    }
}
