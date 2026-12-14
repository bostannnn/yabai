import SwiftUI

public extension EnvironmentValues {
    @Entry var loopAmbientActive = true
    @Entry var loopReadingPane = false
}

public enum LoopReadingLayout {
    public static let title = DesignTokens.Typography.panelTitle.adjusted(size: 32, lineHeight: 33, weight: 810)
    public static let jacketWidth: CGFloat = 110
    public static let stripWidth: CGFloat = 128
    public static let smallWidth: CGFloat = 90
    public static let titleLines = 4
    public static func paneWidth(_ size: CGSize, largeType: Bool) -> CGFloat? {
        guard size.width >= 680, size.width > size.height, !largeType else { return nil }
        return min(420, max(320, size.width * 0.35))
    }
}

public struct LoopShelfToggle: View {
    @Environment(\.loopColors) private var colors
    @Binding var hidden: Bool
    public init(hidden: Binding<Bool>) { _hidden = hidden }
    public var body: some View {
        AppTextButton(contentColor: colors.action, action: { hidden.toggle() }) {
            HStack(spacing: AppLayout.headingGap) {
                AppIcon(hidden ? .CollectionsBookmark : .VisibilityOff, size: AppLayout.fieldIcon)
                Text(hidden ? "Show shelves" : "Hide shelves")
            }.frame(minHeight: AppLayout.menuItemHeight)
        }
    }
}

/// Only the background receives timeline updates. Removing the timeline also stops its clock.
public struct LoopAmbientField: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.scenePhase) private var scene
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.loopAmbientActive) private var active
    @State private var visible = false
    let cover: AppCoverColors?
    public init(cover: AppCoverColors?) { self.cover = cover }
    static func canAnimate(visible: Bool, active: Bool, reduced: Bool, contrast: Bool) -> Bool {
        visible && active && !reduced && !contrast
    }
    public var body: some View {
        LinearGradient(colors: [cover?.tintStart.color ?? colors.raised, cover?.tintEnd.color ?? colors.raised],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                if Self.canAnimate(visible: visible, active: active && scene == .active,
                                   reduced: reduced, contrast: colors.highContrast) {
                    TimelineView(.animation(minimumInterval: 1.0 / 24)) { frame in
                        glow((1 - cos(frame.date.timeIntervalSinceReferenceDate * .pi / 11)) / 2)
                    }
                } else if !colors.highContrast { glow(0) }
            }
            .onScrollVisibilityChange(threshold: 0.1) { visible = $0 }
            .onDisappear { visible = false }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
    private func glow(_ phase: Double) -> some View {
        GeometryReader { proxy in
            let accent = cover?.accent.color ?? colors.action
            RadialGradient(colors: [accent.opacity(0.29), accent.opacity(0)],
                           center: UnitPoint(x: 0.94 - 0.24 * phase, y: 0.20 + 0.48 * phase),
                           startRadius: 0, endRadius: proxy.size.width * 0.78)
        }
    }
}
