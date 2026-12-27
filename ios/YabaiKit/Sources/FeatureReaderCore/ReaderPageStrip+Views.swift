import SwiftUI
import YabaiUI

func readerStripNeedsJump(_ target: Int, _ first: Int, _ last: Int) -> Bool {
    let span = last - first + 1
    return first - target > span || target - last > span
}

package struct ReaderPageStrip<ID: Hashable, Item: View>: View {
    private let ids: [ID]
    private let target: Int
    private let reversed: Bool
    private let identifier: String
    private let item: (Int, Bool) -> Item

    package init(ids: [ID], selectedIndex: Int, reversed: Bool, identifier: String,
                 @ViewBuilder item: @escaping (_ index: Int, _ selected: Bool) -> Item) {
        self.ids = ids
        self.target = max(0, min(selectedIndex, ids.count - 1))
        self.reversed = reversed
        self.identifier = identifier
        self.item = item
    }

    package var body: some View {
        if !ids.isEmpty {
            PageStripContent(ids: ids, target: target, reversed: reversed, item: item)
                .id(reversed)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityIdentifier(identifier)
        }
    }
}

private struct PageStripContent<ID: Hashable, Item: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var position: ScrollPosition
    @State private var visible: [Int] = []
    @State private var edges: Edge.Set = []
    @State private var following = true
    @State private var animating = false
    @State private var resizePending = false
    let ids: [ID]
    let target: Int
    let reversed: Bool
    let item: (Int, Bool) -> Item

    init(ids: [ID], target: Int, reversed: Bool, item: @escaping (Int, Bool) -> Item) {
        self.ids = ids
        self.target = target
        self.reversed = reversed
        self.item = item
        // Supply the first position before layout, including for a book opened far from page one.
        _position = State(initialValue: ScrollPosition(id: target, anchor: .center))
    }

    private func move(to index: Int) {
        following = true
        resizePending = false
        let nearby = visible.min().flatMap { first in
            visible.max().map { !readerStripNeedsJump(index, first, $0) }
        } ?? false
        withAnimation(nearby && !reduced ? AppMotion.spatial : nil) {
            position.scrollTo(id: index, anchor: .center)
        }
    }

    private func resized() {
        guard following else { return }
        // A new picture can move the selected page even when it belongs to its neighbour.
        // Let any current glide finish, then align to the latest target, never a queued index.
        resizePending = animating
        if !animating { position.scrollTo(id: target, anchor: .center) }
    }

    private var pages: AnyRandomAccessCollection<EnumeratedSequence<[ID]>.Element> {
        let pages = ids.enumerated()
        return reversed ? AnyRandomAccessCollection(pages.reversed()) : AnyRandomAccessCollection(pages)
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: LoopPageLayout.stripGap) {
                ForEach(pages, id: \.offset) { index, id in
                    // The scroll target is an index. A change of edition/spread replaces its picture.
                    ZStack {
                        item(index, index == target).id(id)
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { old, new in
                        if old != new { resized() }
                    }
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, LoopPageLayout.stripSide)
            .padding(.top, LoopPageLayout.stripTop)
        }
        .fixedSize(horizontal: false, vertical: true)
        .defaultScrollAnchor(reversed ? .trailing : .leading, for: .alignment)
        .scrollPosition($position, anchor: .center)
        .onScrollTargetVisibilityChange(idType: Int.self, threshold: 0.01) { visible = $0 }
        .onScrollGeometryChange(for: Edge.Set.self) { geometry in
            var fade: Edge.Set = []
            if geometry.visibleRect.minX > 0 { fade.insert(.leading) }
            if geometry.visibleRect.maxX < geometry.contentSize.width { fade.insert(.trailing) }
            return fade
        } action: { _, value in edges = value }
        .onScrollPhaseChange { _, phase in
            animating = phase == .animating
            if phase == .interacting { following = false }
            if phase == .idle && resizePending { resized() }
        }
        .onChange(of: target) { _, index in move(to: index) }
        .onChange(of: ids.count) { move(to: target) }
        .loopEdgeFade(edges, length: LoopPageLayout.stripFade)
        .environment(\.layoutDirection, .leftToRight)
    }
}
