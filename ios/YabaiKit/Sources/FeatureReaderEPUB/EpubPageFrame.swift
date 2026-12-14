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
let EpubPageHeadSideInset: Float = 48
let EpubPageHeadsTag = "epub-page-heads"
