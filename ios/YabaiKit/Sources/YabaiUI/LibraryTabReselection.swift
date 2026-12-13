import SwiftUI

/// A tap can expand the minimized tab bar without producing a selection. Arm only
/// on Library and let either native selection path cancel the expansion fallback.
@MainActor final class LibraryTabTap {
    private var pending = false

    func began(on tab: AppTab) { pending = tab == .library }
    func selected() { pending = false }

    func finish(on tab: AppTab) -> Bool {
        defer { pending = false }
        return pending && tab == .library
    }
}

#if os(iOS)
import UIKit

/// Installed inside Library so the controller belongs to this window's TabView.
struct LibraryTabReselection: UIViewControllerRepresentable {
    let selection: Binding<AppTab>
    let interaction: LibraryTabTap

    func makeUIViewController(context: Context) -> Observer { Observer() }
    func updateUIViewController(_ observer: Observer, context: Context) {
        observer.bridge = self
        observer.install()
    }
    static func dismantleUIViewController(_ observer: Observer, coordinator: ()) {
        observer.uninstall()
    }

    final class Observer: UIViewController, UIGestureRecognizerDelegate {
        var bridge: LibraryTabReselection?
        private weak var owner: UITabBarController?
        private var proxy: SelectionDelegate?
        private lazy var tap = UITapGestureRecognizer(target: self, action: #selector(barTapped))

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            install()
        }

        func install() {
            guard let controller = tabBarController else { return }
            if let proxy, controller.delegate === proxy { return }
            uninstall()
            owner = controller
            let delegate = SelectionDelegate(original: controller.delegate, observer: self)
            proxy = delegate
            controller.delegate = delegate
            tap.cancelsTouchesInView = false
            tap.delaysTouchesEnded = false
            tap.delegate = self
            controller.tabBar.addGestureRecognizer(tap)
        }

        func uninstall() {
            bridge?.interaction.selected()
            tap.view?.removeGestureRecognizer(tap)
            if let proxy, owner?.delegate === proxy { owner?.delegate = proxy.original }
            owner = nil
            proxy = nil
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard let bridge, touch.view !== owner?.tabBar else { return false }
            bridge.interaction.began(on: bridge.selection.wrappedValue)
            return bridge.selection.wrappedValue == .library
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

        @objc private func barTapped() {
            // Give the native selection callback the first chance to handle this tap.
            DispatchQueue.main.async { [weak self] in
                guard let bridge = self?.bridge,
                      bridge.interaction.finish(on: bridge.selection.wrappedValue) else { return }
                bridge.selection.wrappedValue = .library
            }
        }
    }
}

// Forward SwiftUI's optional delegate methods. Intercept a repeat before UIKit
// can pop a pushed page or skip the SwiftUI setter.
nonisolated private final class SelectionDelegate: NSObject, @MainActor UITabBarControllerDelegate {
    private(set) weak var original: (any UITabBarControllerDelegate)?
    private weak var observer: LibraryTabReselection.Observer?

    init(original: (any UITabBarControllerDelegate)?, observer: LibraryTabReselection.Observer) {
        self.original = original
        self.observer = observer
    }

    @MainActor private func consume(_ repeated: Bool) -> Bool {
        guard let bridge = observer?.bridge else { return false }
        bridge.interaction.selected()
        guard repeated, bridge.selection.wrappedValue == .library else { return false }
        bridge.selection.wrappedValue = .library
        return true
    }

    @MainActor func tabBarController(_ controller: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        if consume(controller.selectedTab === tab) { return false }
        return original?.tabBarController?(controller, shouldSelectTab: tab) ?? true
    }

    @MainActor func tabBarController(_ controller: UITabBarController, shouldSelect viewController: UIViewController) -> Bool {
        if consume(controller.selectedViewController === viewController) { return false }
        return original?.tabBarController?(controller, shouldSelect: viewController) ?? true
    }

    override func responds(to selector: Selector!) -> Bool {
        super.responds(to: selector) || original?.responds(to: selector) == true
    }

    override func forwardingTarget(for selector: Selector!) -> Any? { original }
}
#endif
