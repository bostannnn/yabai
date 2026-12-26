#if DEBUG
import SwiftUI
import YabaiUI

struct LoopFoldTrialPage: View {
    let parts: FoldParts
    // Only the neighbours need the kit's synchronous gathered closure.
    @State private var neighbours = FoldNeighbours()

    var body: some View {
        let layout = parts.layout
        ScrollView {
            VStack(spacing: .zero) {
                ZStack {
                    parts.field.inPage(.field, layout)
                    parts.tools(compact: false).inPage(.tools, layout)
                    parts.words.inPage(.words, layout)
                    parts.tools(compact: true).inPage(.title, layout)
                    parts.covers { neighbours.gathered }.inPage(.pile, layout)
                    parts.window
                }
                parts.list
            }
            .overlay(alignment: .topLeading) {
                // Both overlays start at content y = 0. Neither intercepts touches on books.
                ZStack(alignment: .topLeading) {
                    if parts.marks {
                        FoldMark.edge.inPage(.edge, layout)
                    }
                    bar.inPage(.bar, layout)
                    if parts.marks {
                        FoldCentre(pile: parts.pile) { centre in
                            FoldMark.centre.frame(maxWidth: .infinity).frame(height: layout.header)
                                .inPage(centre, layout)
                        }
                    }
                }
                .allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        .onScrollGeometryChange(for: Float.self) {
            min(1, Float(layout.progress($0.contentOffset.y + $0.contentInsets.top)) * 2)
        } action: { _, value in neighbours.gathered = value }
        .scrollTargetBehavior(FoldSnap(range: layout.range))
        .accessibilityIdentifier("fold-list")
    }

    private var bar: some View {
        let layout = parts.layout
        let end = layout.coverAt(1)
        return ZStack {
            parts.field
            parts.tools(compact: true)
            parts.covers { 1 }.scaleEffect(end.scale).offset(x: end.x, y: end.y)
        }
        .frame(height: layout.bar, alignment: .top).clipped(antialiased: false)
    }
}

@Observable private final class FoldNeighbours {
    var gathered: Float = 0
}

private extension View {
    func inPage(_ layer: FoldLayer, _ layout: FoldLayout) -> some View {
        visualEffect { view, proxy in
            let scroll = -proxy.frame(in: .scrollView(axis: .vertical)).minY
            let pose = layer.pose(layout, scroll)
            return view.scaleEffect(pose.scale)
                .offset(x: pose.x, y: pose.y)
                .offset(y: scroll)
                .opacity(pose.alpha)
        }
    }
}
#endif
