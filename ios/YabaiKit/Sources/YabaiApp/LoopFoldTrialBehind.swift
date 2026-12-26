#if DEBUG
import SwiftUI
import YabaiUI

struct LoopFoldTrialBehind: View {
    let parts: FoldParts
    @State private var offset = FoldOffset()

    var body: some View {
        let layout = parts.layout
        ZStack(alignment: .top) {
            Group {
                parts.field
                parts.tools(compact: false).modifier(Behind(.tools, layout, offset))
                parts.words.modifier(Behind(.words, layout, offset))
                parts.tools(compact: true).modifier(Behind(.title, layout, offset))
                parts.covers { min(1, Float(layout.progress(offset.y)) * 2) }
                    .modifier(Behind(.pile, layout, offset))
                if parts.marks {
                    FoldCentre(pile: parts.pile) { centre in
                        FoldMark.centre.frame(height: layout.header)
                            .modifier(Behind(centre, layout, offset))
                    }
                }
            }
            .allowsHitTesting(false).accessibilityHidden(true)

            ScrollView {
                VStack(spacing: .zero) {
                    parts.window
                    parts.list
                }
            }
            .scrollTargetBehavior(FoldSnap(range: layout.range))
            .onScrollGeometryChange(for: CGFloat.self) {
                min(layout.range + 4, $0.contentOffset.y + $0.contentInsets.top)
            } action: { _, value in offset.y = value }
            .accessibilityIdentifier("fold-list")
            .overlay(alignment: .topLeading) {
                // Above the opaque list even if the header is a frame behind it.
                if parts.marks { FoldMark.edge.modifier(Behind(.edge, layout, offset)) }
            }
            .mask { Rectangle().padding(.top, layout.bar) }
        }
    }
}

@Observable private final class FoldOffset {
    var y: CGFloat = 0
}

private struct Behind: ViewModifier {
    let layer: FoldLayer
    let layout: FoldLayout
    let offset: FoldOffset

    init(_ layer: FoldLayer, _ layout: FoldLayout, _ offset: FoldOffset) {
        self.layer = layer
        self.layout = layout
        self.offset = offset
    }

    func body(content: Content) -> some View {
        let pose = layer.pose(layout, offset.y)
        content.scaleEffect(pose.scale).offset(x: pose.x, y: pose.y).opacity(pose.alpha)
    }
}
#endif
