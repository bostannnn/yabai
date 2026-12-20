import SwiftUI

/// The presenting window owns the tint. A system presentation can move its
/// entire view hierarchy, even when the caller disabled implicit animations.
@MainActor @Observable final class AppSheetBackdrop {
    private(set) var owner: UUID?
    private(set) var opacity: Double = 0

    func show(_ id: UUID) {
        owner = id
        opacity = AppSheetMetrics.dim
    }

    func track(_ id: UUID, opacity: Double) {
        guard owner == id else { return }
        self.opacity = opacity
    }

    func hide(_ id: UUID) {
        // A retiring presentation may disappear after its successor opened.
        guard owner == id else { return }
        owner = nil
        opacity = 0
    }
}

extension EnvironmentValues {
    @Entry var appSheetBackdrop: AppSheetBackdrop? = nil
}

package struct AppSheetBackdropHost: ViewModifier {
    @State private var backdrop = AppSheetBackdrop()

    package init() {}

    package func body(content: Content) -> some View {
        content.environment(\.appSheetBackdrop, backdrop)
            .overlay { BackdropLayer(backdrop: backdrop) }
    }
}

private struct BackdropLayer: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    let backdrop: AppSheetBackdrop

    var body: some View {
        LoopColors.rgb(0x080713)
            .ignoresSafeArea()
            .opacity(backdrop.opacity)
            .animation(reduced ? nil : AppSheetMetrics.animation, value: backdrop.owner)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
