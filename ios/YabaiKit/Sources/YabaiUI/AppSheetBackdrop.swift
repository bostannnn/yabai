import SwiftUI

/// The root page and each sheet have their own backdrop. Only the next presentation
/// drives it, so a third sheet cannot move the page or darken the window again.
@MainActor protocol AppSheetUnderlay: AnyObject {
    func apply(_ step: AppSheetStep, animation: AppSheetStep.Animation?)
}

struct AppSheetStep: Equatable {
    enum Animation: Equatable {
        case spring(AppSheetMotion.Spring, velocity: CGFloat = 0)
        case fade
    }

    var depth: CGFloat = 0
    var side = false
    var moves = false
    var travel: CGFloat { moves ? depth : 0 }
    var opacity: Double { AppSheetMetrics.dim * depth }

    static func pageMoves(bookOpen: Bool, highContrast: Bool, increasedContrast: Bool, reduced: Bool) -> Bool {
        !bookOpen && !highContrast && !increasedContrast && !reduced
    }
}

@MainActor @Observable package final class AppSheetBackdrop {
    package private(set) var owner: UUID?
    @ObservationIgnored private(set) var step = AppSheetStep()
    @ObservationIgnored weak var underlay: (any AppSheetUnderlay)?
    @ObservationIgnored var allowsMovement = true
    @ObservationIgnored private var fades = false

    private func apply(_ spring: AppSheetMotion.Spring, velocity: CGFloat = 0) {
        underlay?.apply(step, animation: fades ? .fade : .spring(spring, velocity: velocity))
    }

    func show(_ id: UUID, side: Bool = false, moves: Bool = true, fades: Bool = false) {
        // Freeze movement for this presentation, including while its owner changes routes.
        if owner != id {
            owner = id
            self.fades = fades
            step.moves = allowsMovement && moves && !fades
        }
        step.side = side
        step.depth = 1
        apply(AppSheetMotion.arrive)
    }

    /// Reduce Motion or more contrast came on under an open sheet: the page goes home at once and stays there.
    func restrain() {
        guard owner != nil, step.moves else { return }
        step.moves = false
        fades = true
        underlay?.apply(step, animation: nil)
    }

    func turn(_ id: UUID, side: Bool) {
        guard owner == id, step.side != side else { return }
        step.side = side
        underlay?.apply(step, animation: nil)
    }

    func follow(_ id: UUID, depth: CGFloat) {
        guard owner == id else { return }
        step.depth = min(1, max(0, depth))
        underlay?.apply(step, animation: nil)
    }

    func settle(_ id: UUID) {
        guard owner == id else { return }
        step.depth = 1
        apply(AppSheetMotion.settle)
    }

    func hide(_ id: UUID, velocity: CGFloat = 0) {
        guard owner == id else { return }
        owner = nil
        step.depth = 0
        apply(AppSheetMotion.leave, velocity: velocity)
    }
}

extension EnvironmentValues {
    @Entry package var appSheetBackdrop: AppSheetBackdrop? = nil
    @Entry package var appBookSheet = false
}

package struct AppSheetBackdropHost: ViewModifier {
    @Environment(\.loopColors) private var colors
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var backdrop = AppSheetBackdrop()
    private let bookOpen: Bool

    package init(bookOpen: Bool = false) { self.bookOpen = bookOpen }

    private func moves(bookOpen: Bool) -> Bool {
        AppSheetStep.pageMoves(bookOpen: bookOpen, highContrast: colors.highContrast,
                               increasedContrast: contrast == .increased, reduced: reduced)
    }

    package func body(content: Content) -> some View {
        content.environment(\.appSheetBackdrop, backdrop)
            #if os(iOS)
            .overlay {
                AppSheetPageLayer(backdrop: backdrop, behind: colors.behindPage)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            #endif
            .onChange(of: moves(bookOpen: bookOpen), initial: true) { _, value in backdrop.allowsMovement = value }
            // A book that opens from a sheet leaves the page where it is. A setting does not wait.
            .onChange(of: moves(bookOpen: false)) { _, value in if !value { backdrop.restrain() } }
    }
}
