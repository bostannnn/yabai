import SwiftUI
import YabaiUI

package struct ReaderLoopDock<Strip: View, Row: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    private let stripVisible: Bool
    private let strip: Strip
    private let row: Row

    package init(stripVisible: Bool, @ViewBuilder strip: () -> Strip, @ViewBuilder row: () -> Row) {
        self.stripVisible = stripVisible
        self.strip = strip()
        self.row = row()
    }

    package var body: some View {
        VStack(spacing: ReaderChromeDefaults.noGap) {
            FoldedStrip(fraction: stripVisible ? 1 : 0, strip: strip)
                .animation(reduced ? nil : AppMotion.spatial, value: stripVisible)
                .opacity(stripVisible ? 1 : 0)
                .animation(reduced ? nil : AppMotion.effects, value: stripVisible)
                .accessibilityHidden(!stripVisible)
                .allowsHitTesting(stripVisible)
            HStack(spacing: AppLayout.countGap) { row }
                .frame(maxWidth: .infinity, minHeight: AppLayout.minimumTouch)
        }
    }
}

/// Clip from the top as the slot shrinks. Removing the strip at zero also cancels
/// its thumbnail work. The controls below it stay anchored at the dock's bottom.
private struct FoldedStrip<Strip: View>: View, Animatable {
    var fraction: CGFloat
    let strip: Strip
    nonisolated var animatableData: CGFloat {
        get { fraction }
        set { fraction = newValue }
    }

    var body: some View {
        if fraction > 0 {
            StripSlot(fraction: min(1, fraction)) { strip }.clipped()
        }
    }
}

private struct StripSlot: Layout {
    let fraction: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews.first?.sizeThatFits(.init(width: proposal.width, height: nil)) ?? .zero
        return CGSize(width: size.width, height: size.height * fraction)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.midX, y: bounds.maxY), anchor: .bottom,
                              proposal: .init(width: bounds.width, height: nil))
    }
}

package struct ReaderDockSeek: View {
    private let position: Float
    private let marks: [Float]
    private let percent, label: String
    private let reversed: Bool
    private let accessibilityValue: String
    private let onPreview: (Float?) -> Void
    private let onSeek: (Float) -> Void
    private let onStep: (AccessibilityAdjustmentDirection) -> Void

    package init(position: Float, marks: [Float] = [], percent: String, label: String, reversed: Bool, accessibilityValue: String,
                 onPreview: @escaping (Float?) -> Void, onSeek: @escaping (Float) -> Void,
                 onStep: @escaping (AccessibilityAdjustmentDirection) -> Void) {
        self.position = position
        self.marks = marks
        self.percent = percent
        self.label = label
        self.reversed = reversed
        self.accessibilityValue = accessibilityValue
        self.onPreview = onPreview
        self.onSeek = onSeek
        self.onStep = onStep
    }

    package var body: some View {
        LoopReaderProgress(value: position, marks: marks, reversed: reversed, percent: percent, position: label,
                           onPreview: onPreview, onSelected: onSeek)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Reading position")
            .accessibilityIdentifier("reader-page-slider")
            .accessibilityValue(accessibilityValue)
            .accessibilityCustomContent("Progress", Text(percent), importance: .high)
            .accessibilityAdjustableAction(onStep)
    }
}

package struct ReaderDockFinish: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    private let identifier: String
    private let action: (() -> Void)?

    package init(identifier: String, action: (() -> Void)?) {
        self.identifier = identifier
        self.action = action
    }

    package var body: some View {
        // Keep a zero-width neighbour in the row, preserving its last gap. The button itself
        // goes, or VoiceOver would still find it past the bar's edge.
        ZStack(alignment: .leading) {
            if let action {
                LoopReaderAction("check", "Finish book", identifier, action: action).fixedSize()
                    .transition(.opacity)
            }
        }
        .animation(reduced ? nil : AppMotion.effects, value: action != nil)
        .frame(width: action == nil ? 0 : AppLayout.minimumTouch, height: AppLayout.minimumTouch, alignment: .leading)
        .clipped()
        .animation(reduced ? nil : AppMotion.spatial, value: action != nil)
    }
}
