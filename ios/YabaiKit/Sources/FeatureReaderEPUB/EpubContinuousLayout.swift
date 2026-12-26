import CoreModel
import FeatureReaderCore
import Foundation

/// Loop's 75/46 padding belongs to the text. Its end clearances travel offscreen
/// with the first and last chapters. The scroll view itself covers the window.
struct EpubScrollEdges: Equatable {
    static let chapterTop: CGFloat = 75
    static let chapterBottom: CGFloat = 46
    static let gap = chapterTop + chapterBottom
    let top: CGFloat
    let bottom: CGFloat
    let viewport: CGFloat

    init(height: CGFloat, safeArea: ReaderFrameInsets) {
        top = min(height / 3, max(Self.chapterTop, safeArea.top + 12))
        bottom = min(height / 3, max(Self.chapterBottom, safeArea.bottom + 12))
        viewport = height - top - bottom
    }
}

extension EpubPublicationModel {
    func scrollChapterStarts(entries: [EpubTocEntry]) -> Set<Int> {
        guard !entries.isEmpty else { return Set(readingOrder.indices.dropFirst()) }
        let hrefs = Set(entries.epubTocChapterIndices().map { textKey(entries[$0].href) })
        return Set(readingOrder.indices.dropFirst().filter { hrefs.contains(textKey(epubRemoveFragment(readingOrder[$0].href))) })
    }
}

/// Only adjacent, measured documents can extend the scrollable range. Coordinates are
/// relative to the anchor, so attaching a previous document never moves the current one.
struct EpubContinuousLayout {
    let sections: [Int: Range<CGFloat>]
    let start: CGFloat
    let end: CGFloat
    let viewport: CGFloat
    let count: Int

    init?(heights: [Int: CGFloat], anchor: Int, origin: CGFloat, viewport: CGFloat, count: Int, chapterStarts: Set<Int> = []) {
        guard (0..<count).contains(anchor), viewport > 0, let height = heights[anchor] else { return nil }
        // Bound simultaneous WebViews even for a run of empty title pages.
        func extent(_ value: CGFloat) -> CGFloat { max(ceil(value), ceil(viewport / 4)) }
        var first = origin, last = first + extent(height)
        var ranges = [anchor: first..<last]
        var index = anchor - 1
        while index >= 0, let height = heights[index] {
            let end = first - (chapterStarts.contains(index + 1) ? EpubScrollEdges.gap : 0)
            let previous = end - extent(height)
            ranges[index] = previous..<end
            first = previous
            index -= 1
        }
        index = anchor + 1
        while index < count, let height = heights[index] {
            let start = last + (chapterStarts.contains(index) ? EpubScrollEdges.gap : 0)
            let next = start + extent(height)
            ranges[index] = start..<next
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

    /// A blocked drag at the bottom still shows the short resource we jumped to.
    func focusAfterDrag(_ focus: Int?, from startY: CGFloat, to y: CGFloat) -> Int? {
        clamp(startY) == clamp(y) ? focus : nil
    }

    func index(at y: CGFloat) -> Int? {
        guard y >= start, y < end else { return nil }
        // A chapter break belongs to the following chapter. Its locator stays
        // at zero throughout the gap, never creating progress in blank space.
        return sections.compactMap { $0.value.upperBound > y ? $0.key : nil }.min()
    }

    // Five visible quarter-screen sections plus two spares on each side.
    static let chapterLimit = 9

    /// Request neighbours in parallel, even before a short title has a height.
    /// With fewer visible sections we can look three chapters in both directions.
    func window(at y: CGFloat) -> ClosedRange<Int>? {
        guard let first = index(at: y) else { return nil }
        let last = sections.filter { $0.value.lowerBound < y + viewport }.keys.max().map { max(first, $0) } ?? first
        let spare = min(3, (Self.chapterLimit - (last - first + 1)) / 2)
        return max(0, first - spare)...min(count - 1, last + spare)
    }

    /// Reuse the last few navigators on reversal. Evict only to make room for a
    /// missing neighbour, starting at the far end of the previously loaded range.
    func preload(at y: CGFloat, loaded: Set<Int>) -> (load: Int, evict: Int?)? {
        guard let window = window(at: y), let first = index(at: y),
              let missing = window.filter({ !loaded.contains($0) }).min(by: {
                  abs($0 - first) < abs($1 - first)
              }) else { return nil }
        guard loaded.count >= Self.chapterLimit else { return (missing, nil) }
        let farthest = loaded.filter { !window.contains($0) }.max { abs($0 - first) < abs($1 - first) }
        guard let farthest else { return nil }
        return (missing, farthest)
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
