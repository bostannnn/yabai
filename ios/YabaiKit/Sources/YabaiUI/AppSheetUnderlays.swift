#if os(iOS)
import SwiftUI
import UIKit

/// Retarget from the current picture, including when a second sheet opens during an exit.
private extension CALayer {
    static var step: String { "yabai.step" }

    func stepAnimation(_ path: String, from: Any, animation: AppSheetStep.Animation?, lead: Bool = false) {
        guard let animation else { removeAnimation(forKey: Self.step); return }
        let change = change(path, animation, lead: lead)
        change.fromValue = from
        add(change, forKey: Self.step)
    }

    /// Draws what is in this view elsewhere and leaves the view where it is, for as long as it takes.
    /// The transform itself must stay untouched: safe areas, touches and VoiceOver's frames are measured through it, and
    /// anything can ask for them again. The keyboard did, while the page stood back, and the page lost the room for the clock.
    func draw(at transform: CATransform3D, animation: AppSheetStep.Animation?) {
        let home = CATransform3DIsIdentity(transform)
        if animation == nil, home { removeAnimation(forKey: Self.step); return }
        let from = presentation()?.sublayerTransform ?? sublayerTransform
        let path = "sublayerTransform"
        let change = animation.map { change(path, $0) } ?? CABasicAnimation(keyPath: path)
        change.fromValue = animation == nil ? transform : from
        change.toValue = transform
        change.isRemovedOnCompletion = home
        change.fillMode = home ? .removed : .both
        add(change, forKey: Self.step)
    }

    private func change(_ path: String, _ animation: AppSheetStep.Animation, lead: Bool = false) -> CABasicAnimation {
        let change: CABasicAnimation
        switch animation {
        case .fade:
            change = CABasicAnimation(keyPath: path)
            change.duration = AppSheetMotion.fade
        case let .spring(spring, velocity):
            let motion = lead ? AppSheetMotion.Spring(stiffness: spring.stiffness * 9, ratio: 1) : spring
            let moving = CASpringAnimation(keyPath: path)
            moving.stiffness = motion.stiffness
            moving.damping = motion.damping
            moving.initialVelocity = velocity
            moving.duration = moving.settlingDuration
            change = moving
        }
        return change
    }
}

/// Moves a sheet and the page behind it on the render server. SwiftUI would lay out a grid of covers and a sheet full
/// of rows again for each frame of the way. Here both are drawn once and moved as pictures, on one clock.
@MainActor final class AppSheetPageView: UIView, AppSheetUnderlay {
    private let dim = CALayer()
    private let corners = (0..<4).map { _ in CAShapeLayer() }
    private var step = AppSheetStep()
    private var placed = CGSize.zero
    var behind: UIColor = .black { didSet { if step.travel > 0 { paint() } } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        dim.backgroundColor = UIColor(red: 8 / 255, green: 7 / 255, blue: 19 / 255, alpha: 1).cgColor
        dim.opacity = 0
        layer.addSublayer(dim)
        corners.forEach {
            $0.isHidden = true
            $0.transform = CATransform3DMakeScale(0.001, 0.001, 1)
            layer.addSublayer($0)
        }
    }

    @available(*, unavailable) required init?(coder: NSCoder) { nil }

    private var host: UIView? { window?.rootViewController?.view }

    override func layoutSubviews() {
        super.layoutSubviews()
        AppSheetStage.still {
            dim.frame = bounds
            let radius = step.side ? AppSheetMotion.wideCorner : AppSheetMotion.phoneCorner
            for (index, corner) in corners.enumerated() {
                let right = index % 2 == 1, bottom = index > 1
                corner.position = CGPoint(x: right ? bounds.maxX : 0, y: bottom ? bounds.maxY : 0)
                corner.path = Self.outside(radius: radius, x: right ? -1 : 1, y: bottom ? -1 : 1)
            }
        }
        if placed != bounds.size, step.depth > 0 { draw(animation: nil) }
        placed = bounds.size
    }

    /// What a round corner leaves of a square one, a hair wider than the page itself.
    private static func outside(radius: CGFloat, x: CGFloat, y: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -x, y: -y))
        path.addLine(to: CGPoint(x: radius * x, y: -y))
        path.addLine(to: CGPoint(x: radius * x, y: 0))
        // The quarter circle, as the usual single curve.
        let near = radius * (1 - 0.5523)
        path.addCurve(to: CGPoint(x: 0, y: radius * y), control1: CGPoint(x: near * x, y: 0), control2: CGPoint(x: 0, y: near * y))
        path.addLine(to: CGPoint(x: -x, y: radius * y))
        path.closeSubpath()
        return path
    }

    private func paint() {
        host?.backgroundColor = behind
        corners.forEach { $0.fillColor = behind.cgColor }
    }

    private func draw(animation: AppSheetStep.Animation?) {
        guard let host else { return }
        host.layer.draw(at: AppSheetMotion(side: step.side).page(depth: step.travel, size: host.bounds.size,
                                                                 statusBar: window?.safeAreaInsets.top ?? 0),
                        animation: step.moves ? animation : nil)
    }

    private func place() {
        dim.opacity = Float(step.opacity)
        let share = max(0.001, AppSheetMotion.corner(depth: step.travel))
        for corner in corners {
            corner.isHidden = !step.moves
            corner.transform = CATransform3DMakeScale(share, share, 1)
        }
    }

    func apply(_ next: AppSheetStep, animation: AppSheetStep.Animation?) {
        let fromDim = dim.presentation()?.opacity ?? dim.opacity
        let fromCorners = corners.map { $0.presentation()?.transform ?? $0.transform }
        let changedSide = step.side != next.side
        let needsPaint = !step.moves || step.depth == 0
        step = next
        AppSheetStage.still {
            if needsPaint && step.travel > 0 { paint() }
            if changedSide { setNeedsLayout(); layoutIfNeeded() }
            place()
        }
        draw(animation: animation)
        dim.stepAnimation("opacity", from: fromDim, animation: animation)
        for (corner, start) in zip(corners, fromCorners) {
            corner.stepAnimation("transform", from: start, animation: step.moves ? animation : nil, lead: step.depth > 0)
        }
    }
}

struct AppSheetPageLayer: UIViewRepresentable {
    let backdrop: AppSheetBackdrop
    let behind: Color

    func makeUIView(context: Context) -> AppSheetPageView {
        let view = AppSheetPageView()
        backdrop.underlay = view
        return view
    }

    func updateUIView(_ view: AppSheetPageView, context: Context) {
        backdrop.underlay = view
        view.behind = UIColor(behind).resolvedColor(with: view.traitCollection)
    }
}

/// Only this panel darkens. Its stroke sits above the tint, and both travel with the
/// presentation. Inline reader panels have no presentation to transform.
struct AppSheetShade: UIViewRepresentable {
    let backdrop: AppSheetBackdrop
    let place: AppSheetPlace?
    let side: Bool

    func makeUIView(context: Context) -> Shade {
        let view = Shade()
        backdrop.underlay = view
        return view
    }

    func updateUIView(_ view: Shade, context: Context) {
        view.place = place
        view.dim.maskedCorners = side
            ? [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner]
            : [.layerMinXMinYCorner, .layerMaxXMinYCorner]
    }

    final class Shade: UIView, AppSheetUnderlay {
        weak var place: AppSheetPlace?
        let dim = CALayer()

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            dim.backgroundColor = UIColor(red: 8 / 255, green: 7 / 255, blue: 19 / 255, alpha: 1).cgColor
            dim.opacity = 0
            dim.cornerRadius = AppSheetMetrics.radius
            layer.addSublayer(dim)
        }

        @available(*, unavailable) required init?(coder: NSCoder) { nil }

        override func layoutSubviews() {
            super.layoutSubviews()
            AppSheetStage.still { dim.frame = bounds }
        }

        func apply(_ step: AppSheetStep, animation: AppSheetStep.Animation?) {
            let fromDim = dim.presentation()?.opacity ?? dim.opacity
            AppSheetStage.still { dim.opacity = Float(step.opacity) }
            dim.stepAnimation("opacity", from: fromDim, animation: animation)
            guard let place, let host = place.stage.host else { return }
            let center = CGPoint(x: place.panel.midX - host.bounds.midX, y: place.panel.midY - host.bounds.midY)
            host.layer.draw(at: AppSheetMotion(side: step.side).coveredSheet(depth: step.travel, centerFromHost: center),
                            animation: step.moves ? animation : nil)
            if step.moves { place.stage.stop() }
        }
    }
}
#endif
