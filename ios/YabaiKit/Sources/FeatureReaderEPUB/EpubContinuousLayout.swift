import Foundation

/// Only adjacent, measured documents can extend the scrollable range. Coordinates are
/// relative to the anchor, so attaching a previous document never moves the current one.
struct EpubContinuousLayout {
    let sections: [Int: Range<CGFloat>]
    let start: CGFloat
    let end: CGFloat
    let viewport: CGFloat
    let count: Int

    init?(heights: [Int: CGFloat], anchor: Int, origin: CGFloat, viewport: CGFloat, count: Int) {
        guard (0..<count).contains(anchor), viewport > 0, let height = heights[anchor] else { return nil }
        // Bound simultaneous WebViews even for a run of empty title pages.
        func extent(_ value: CGFloat) -> CGFloat { max(ceil(value), ceil(viewport / 4)) }
        var first = origin, last = first + extent(height)
        var ranges = [anchor: first..<last]
        var index = anchor - 1
        while index >= 0, let height = heights[index] {
            let previous = first - extent(height)
            ranges[index] = previous..<first
            first = previous
            index -= 1
        }
        index = anchor + 1
        while index < count, let height = heights[index] {
            let next = last + extent(height)
            ranges[index] = last..<next
            last = next
            index += 1
        }
        sections = ranges
        start = first
        end = last
        self.viewport = viewport
        self.count = count
    }

    func clamp(_ y: CGFloat) -> CGFloat { max(start, min(y, end - viewport)) }

    func index(at y: CGFloat) -> Int? {
        sections.first { $0.value.contains(y) }?.key
    }

    /// Keep adjacent chapters on each side. Look one further when that neighbour
    /// itself fits on a screen, so a flick can cross a short title into the text.
    func window(at y: CGFloat) -> ClosedRange<Int>? {
        let visible = sections.filter { $0.value.upperBound > y && $0.value.lowerBound < y + viewport }
        guard let first = visible.keys.min(), let last = visible.keys.max() else { return nil }
        func spare(_ index: Int) -> Int {
            guard let span = sections[index] else { return 1 }
            return span.upperBound - span.lowerBound < viewport ? 2 : 1
        }
        return max(0, first - spare(first - 1))...min(count - 1, last + spare(last + 1))
    }

    static func scrollIdentifier(_ locator: EpubLocator?, in model: EpubPublicationModel) -> String? {
        locator.flatMap(model.readingOrderIndexOf).map { "epub-scroll-\($0)" }
    }

    func location(at y: CGFloat, in publication: EpubPublicationModel, focused: Int? = nil) -> EpubNavigatorLocation? {
        let index = focused.flatMap { index -> Int? in
            guard let range = sections[index], range.lowerBound < y + viewport, range.upperBound > y else { return nil }
            return index
        } ?? self.index(at: y)
        guard let index, let range = sections[index], publication.readingOrder.indices.contains(index) else { return nil }
        let link = publication.readingOrder[index]
        let extent = range.upperBound - range.lowerBound
        let ratio = max(0, min(1, Double((y - range.lowerBound) / extent)))
        let groups = publication.positionsByReadingOrder
        let positions = groups.indices.contains(index) ? groups[index] : []
        // Use the same position rounding as Readium's EPUBViewportAndLocationCalculator.
        let position = Int(ceil(ratio * Double(max(positions.count - 1, 0))))
        var locator = positions.indices.contains(position) ? positions[position] :
            EpubLocator(href: link.href, mediaType: link.mediaType ?? "application/xhtml+xml", title: link.title)
        let lower = positions.first?.locations.totalProgression ?? Double(index) / Double(count)
        let upper = groups.indices.contains(index + 1) ? groups[index + 1].first?.locations.totalProgression : nil
        let limit = upper ?? Double(index + 1) / Double(count)
        locator.locations.progression = ratio
        locator.locations.totalProgression = lower + max(0, limit - lower) * ratio
        locator.locations.fragments = []
        let atEnd = sections[count - 1] != nil && y + viewport >= end - 1
        return EpubNavigatorLocation(locator: locator, page: .init(pageIndex: 0, totalPages: nil), isAtBookEnd: atEnd)
    }
}
