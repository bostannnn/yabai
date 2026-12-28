import CoreModel

struct EpubViewportSpacing: Hashable, Sendable {
    var containerInset: Float
    var contentPaddingPx: Int
}
func epubViewportSpacing(isLandscape: Bool, isCompact: Bool) -> EpubViewportSpacing {
    EpubViewportSpacing(containerInset: isCompact ? 40 : 56, contentPaddingPx: isLandscape ? 24 : 12)
}
func buildEpubPageHeads(_ bookTitle: String, _ chapterTitle: String?, isSpread: Bool, isChapterStart: Bool) -> [String] {
    guard let chapter = chapterTitle.map(trimmed), !chapter.isEmpty, !isChapterStart else { return [] }
    return isSpread ? [trimmed(bookTitle), chapter] : [chapter]
}
struct EpubFrameLocation: Hashable, Sendable {
    var currentHref: String?
    var currentProgress: Double
    var currentPage: Int
    var pageCount: Int
    var secondSpreadPage: Int?
    var resourcePage: EpubResourcePage
    static func == (a: Self, b: Self) -> Bool {
        a.currentHref.map(textKey) == b.currentHref.map(textKey) && a.currentProgress.bitPattern == b.currentProgress.bitPattern
            && a.currentPage == b.currentPage && a.pageCount == b.pageCount && a.secondSpreadPage == b.secondSpreadPage && a.resourcePage == b.resourcePage
    }
    func hash(into h: inout Hasher) {
        h.combine(currentHref.map(textKey)); h.combine(currentProgress.bitPattern); h.combine(currentPage)
        h.combine(pageCount); h.combine(secondSpreadPage); h.combine(resourcePage)
    }
}
extension EpubReaderScreenState {
    /// What the line under the page describes. During an automatic turn that is the page on its way in, all of it:
    /// its number beside the old page's chapter would say "End of chapter" on the first page of the next one.
    var frameLocation: EpubFrameLocation {
        guard let incoming, let model = publication?.model else {
            return .init(currentHref: currentHref, currentProgress: currentProgress, currentPage: currentPage,
                         pageCount: pageCount, secondSpreadPage: secondSpreadPage, resourcePage: framePage)
        }
        let locator = incoming.locator.withReadingOrderIndex(model.readingOrderIndexOf(incoming.locator))
        return .init(currentHref: epubRemoveFragment(locator.href),
                     currentProgress: locator.locations.totalProgression ?? currentProgress,
                     currentPage: currentPage, pageCount: pageCount,
                     secondSpreadPage: incoming.page.totalPages == nil ? nil : model.epubSecondSpreadPage(
                        locator: locator, resourcePage: incoming.page, resourcePositions: bookProgress.resourcePositions),
                     resourcePage: incoming.page)
    }
}
let EpubPageHeadSideInset: Float = 48
let EpubPageHeadsTag = "epub-page-heads"
