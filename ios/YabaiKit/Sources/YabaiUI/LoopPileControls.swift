import SwiftUI

/// LibraryHome / libraryFold. The same faces are used over the field in every theme.
package enum LoopPileType {
    package static let title = LoopControlType.style(27, AppWeight.heavy, -0.052 * 27).adjusted(lineHeight: 27 * 1.12)
    package static let least = title.adjusted(size: 20, lineHeight: 20 * 1.12)
    package static let line = LoopControlType.style(15, 650, -0.2).adjusted(lineHeight: 19.5)
    package static let fact = LoopControlType.style(12.5, 620, -0.1).adjusted(lineHeight: 17)
    package static let smallTitle = LoopControlType.style(15.5, AppWeight.heading, -0.6).adjusted(lineHeight: 18.5)
    package static let number = LoopControlType.style(15, AppWeight.heading, -0.3).adjusted(lineHeight: 19)
    package static let widest: CGFloat = 560
    package static let lineHeight: CGFloat = 5
    package static let barStart: CGFloat = 66
    package static let barLine: CGFloat = 150
    package static let barHeight: CGFloat = 3
    package static let focusRing: CGFloat = 3
    package static let lineGap: CGFloat = 3
    package static let gap: CGFloat = 7
    package static let numberStart: CGFloat = 11
}

/// The art is in a separate layer. Only the system button owns the press.
package struct LoopPileHit: View {
    let pile: AppCoverPileState
    let press: (Bool) -> Void
    let action: () -> Void
    @State private var tap = PileTap()

    package init(pile: AppCoverPileState, press: @escaping (Bool) -> Void = { _ in }, action: @escaping () -> Void) {
        self.pile = pile
        self.press = press
        self.action = action
    }

    package var body: some View {
        Button {
            if tap.stayed { action() }
        } label: {
            Color.clear.contentShape(Rectangle())
        }
        .buttonStyle(ReportPress(report: press))
        .focusable(false)
        .observePileTap(tap, pile: pile)
    }

    private struct ReportPress: ButtonStyle {
        let report: (Bool) -> Void
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .onChange(of: configuration.isPressed) { _, down in report(down) }
                .onDisappear { report(false) }
        }
    }
}

/// A quick flick may have only a down and an up, both inside a large button.
@MainActor package final class PileTap {
    private var start = CGPoint.zero
    package init() {}
    package private(set) var stayed = true
    func begin(_ point: CGPoint, pile: AppCoverPileState) {
        start = point
        stayed = !pile.isUnderWay
    }
    func sample(_ point: CGPoint) {
        if pileDirection(point.x - start.x, point.y - start.y) != .undecided { stayed = false }
    }
}

package extension View {
    @MainActor func observePileTap(_ tap: PileTap, pile: AppCoverPileState) -> some View {
        #if os(iOS)
        gesture(TapObserver(tap: tap, pile: pile))
        #else
        self
        #endif
    }
}

#if os(iOS)
import UIKit

/// Never recognizes or delays a touch. The pile and the scroll view still arbitrate the pan.
private struct TapObserver: UIGestureRecognizerRepresentable {
    let tap: PileTap
    let pile: AppCoverPileState

    func updateUIGestureRecognizer(_ observer: Observer, context: Context) {
        observer.tap = tap
        observer.pile = pile
    }

    func makeUIGestureRecognizer(context: Context) -> Observer {
        let observer = Observer(target: nil, action: nil)
        observer.tap = tap
        observer.pile = pile
        observer.cancelsTouchesInView = false
        observer.delaysTouchesEnded = false
        return observer
    }

    final class Observer: UIGestureRecognizer {
        var tap: PileTap?
        weak var pile: AppCoverPileState?
        // The button recognizes at touch-down, and UIKit would then stop telling this one where the finger goes.
        override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
        override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            if let pile, let point = touches.first?.location(in: nil) { tap?.begin(point, pile: pile) }
        }
        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
            if let point = touches.first?.location(in: nil) { tap?.sample(point) }
        }
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
            if let point = touches.first?.location(in: nil) { tap?.sample(point) }
            state = .failed
        }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
            state = .failed
        }
    }
}
#endif

package extension View {
    func pileMenu<Preview: View>(_ actions: [AppContextAction], @ViewBuilder preview: @escaping () -> Preview) -> some View {
        contextMenu {
            ForEach(actions) { item in
                if item.dividerBefore { Divider() }
                item.nativeMenuButton
            }
        } preview: { preview() }
    }
}

/// Capsule counterpart of LoopReadingControl over art.
package struct LoopPileGlass: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast
    let selected: Bool
    package init(selected: Bool) { self.selected = selected }

    package var body: some View {
        if selected {
            Capsule().fill(colors.coverInk)
        } else if colors.highContrast || contrast == .increased || opaque {
            Capsule().fill(colors.background).overlay {
                Capsule().strokeBorder(colors.coverInk, lineWidth: AppLayout.hairline)
            }
        } else {
            Capsule().fill(LinearGradient(colors: [.white.opacity(0.29), .white.opacity(0.13)],
                                          startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay {
                    Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.08)],
                                                         startPoint: .top, endPoint: .bottom), lineWidth: AppLayout.hairline)
                }
        }
    }
}
