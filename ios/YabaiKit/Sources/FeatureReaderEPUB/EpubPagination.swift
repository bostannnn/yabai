import Foundation

/// Readium Swift reports a locator and the visible range of its resource in
/// the same update. Keep them together, like Kotlin's PaginationListener.
/// A position in the publication can cover several screens (and vice versa).
struct EpubPagination {
    private(set) var visible: EpubNavigatorLocation?
    var destination: EpubLocator?

    init(initial: EpubLocator?) { destination = initial }

    mutating func receive(_ locator: EpubLocator, range: ClosedRange<Double>,
                          publication: EpubPublicationModel, blankColumn: Bool) -> EpubNavigatorLocation? {
        // The unloaded spread reports 0...0. In paged mode the width of
        // the range is one window, even in a two-column spread.
        let span = range.upperBound - range.lowerBound
        guard span > 0, let count = Int(exactly: (1 / span).rounded()), count > 0,
              let index = Int(exactly: (range.lowerBound / span).rounded()), (0..<count).contains(index),
              let resource = publication.readingOrderIndexOf(locator) else { return nil }

        if let destination {
            guard isSameEpubResource(destination.href, locator.href) else { return nil }
            // Readium positions a text quote or fragment before considering progression.
            if destination.locations.fragments.isEmpty, destination.text.highlight == nil,
               let progress = destination.locations.progression, progress > 0,
               index == 0, progress * Double(count) >= 1, count > 1 { return nil }
        } else if let previous = visible, let origin = publication.readingOrderIndexOf(previous.locator) {
            // Both the native swipe and goBackward load the previous resource
            // at .end. Its start may be reported while that scroll is pending.
            if resource == origin - 1 && index != count - 1 { return nil }
            if resource == origin + 1 && index != 0 { return nil }
        }
        let page = EpubResourcePage(pageIndex: index, totalPages: count,
            isSecondColumnBlank: index == count - 1 && blankColumn)
        let event = EpubNavigatorLocation(locator: locator, page: page, isAtBookEnd: isEpubBookEnd(
            isLastResource: resource == publication.readingOrder.count - 1, isScrollMode: false,
            pageIndex: index, totalPages: count, scrolledToResourceEnd: nil))
        destination = nil
        guard visible != event else { return nil }
        visible = event
        return event
    }
}
