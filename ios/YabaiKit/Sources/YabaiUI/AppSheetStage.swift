#if os(iOS)
import SwiftUI
import UIKit

/// The transparent presentation that carries one sheet. Its content is laid out in place and brought in from the edge.
@MainActor final class AppSheetStage {
    static let shadowReach: CGFloat = 48
    static let key = "yabai.sheet"
    weak var host: UIView?

    static func still(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }

    /// Out of sight until the first layout is done, but in its place: a sheet laid out elsewhere measures the wrong safe area.
    func wait(in host: UIView) {
        self.host = host
        Self.still { host.layer.opacity = 0 }
    }

    func rest() {
        guard let host else { return }
        Self.still { host.layer.opacity = 1 }
    }

    /// The panel changed its edge on the way in. It is where it belongs already; only the old way ends.
    func stop() { host?.layer.removeAnimation(forKey: Self.key) }

    func arrive(place: AppSheetPlace, fades: Bool) {
        guard let host else { return }
        let old = host.layer.presentation()?.sublayerTransform
        let running = host.layer.animation(forKey: Self.key) != nil
        rest()
        if fades { return fade(host, from: running ? host.layer.presentation()?.opacity ?? 0 : 0, to: 1) }
        let start = running ? old ?? CATransform3DIdentity : Self.away(place.way, place)
        spring(host, from: start, AppSheetMotion.arrive, velocity: 0, duration: nil)
    }

    /// A picture of the sheet leaves. The presentation itself ends at once, so the page under it takes touches again,
    /// and a view that drops its sheet without a word still sees it out.
    func leave(place: AppSheetPlace, fades: Bool) {
        guard let host, let window = host.window, let picture = host.snapshotView(afterScreenUpdates: false) else { return }
        picture.frame = host.convert(host.bounds, to: window)
        picture.isUserInteractionEnabled = false
        picture.accessibilityElementsHidden = true
        window.addSubview(picture)
        // What follows the sheet can keep the app busy before the presentation has really gone. It must not stand behind its picture.
        Self.still { host.layer.opacity = 0 }
        CATransaction.begin()
        CATransaction.setCompletionBlock { picture.removeFromSuperview() }
        if fades {
            Self.still { picture.layer.opacity = 0 }
            fade(picture, from: 1, to: 0)
        } else {
            let way = place.way, far = way + Self.shadowReach
            let push = max(0, place.velocity / far)
            Self.still { picture.layer.transform = Self.away(far, place) }
            let time = AppSheetMotion.leave.time(covering: way / max(1, far), velocity: push)
            spring(picture, "transform", from: CATransform3DIdentity, AppSheetMotion.leave, velocity: push, duration: time)
        }
        CATransaction.commit()
    }

    private static func away(_ way: CGFloat, _ place: AppSheetPlace) -> CATransform3D {
        CATransform3DMakeTranslation(place.side ? place.towardsEdge * way : 0, place.side ? 0 : way, 0)
    }

    private func spring(_ host: UIView, _ path: String = "sublayerTransform", from: CATransform3D, _ spring: AppSheetMotion.Spring, velocity: CGFloat, duration: TimeInterval?) {
        let animation = CASpringAnimation(keyPath: path)
        animation.stiffness = spring.stiffness
        animation.damping = spring.damping
        animation.initialVelocity = velocity
        animation.duration = duration ?? animation.settlingDuration
        animation.fromValue = from
        host.layer.add(animation, forKey: Self.key)
    }

    private func fade(_ host: UIView, from: Float, to: Float) {
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = from
        animation.toValue = to
        animation.duration = AppSheetMotion.fade
        host.layer.add(animation, forKey: Self.key)
    }
}

/// Hands the presentation's own view to the stage before its first frame, and says when it is ready to move.
struct AppSheetStageProbe: UIViewControllerRepresentable {
    let stage: AppSheetStage
    let ready: () -> Void
    let gone: () -> Void

    func makeUIViewController(context: Context) -> Probe { Probe() }
    func updateUIViewController(_ probe: Probe, context: Context) { probe.stage = stage; probe.ready = ready; probe.gone = gone }

    final class Probe: UIViewController {
        var stage: AppSheetStage?
        var ready: (() -> Void)?
        var gone: (() -> Void)?
        private var started = false

        private var presentation: UIViewController {
            var top: UIViewController = self
            while let next = top.parent { top = next }
            return top
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            if !started { stage?.wait(in: presentation.view) }
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard !started else { return }
            started = true
            ready?()
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            // Another full screen over this one makes it disappear too, and it comes back.
            if presentation.isBeingDismissed { gone?() }
        }
    }
}
#endif
