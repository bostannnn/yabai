import CoreModel
import Foundation

private let numberedTitle = #"(?i)^(chapter\b|\d{1,3}(?=[.:)\s—–-]|$))"#

func epubReaderSubtitle(chapterTitle: String?, number: Int?) -> String? {
    let title = nonblank(chapterTitle.map(trimmed))
    guard let number, title?.range(of: numberedTitle, options: .regularExpression) == nil else { return title }
    let ordinal = "Chapter \(number)"
    return title.map { "\(ordinal) · \($0)" } ?? ordinal
}

/// Resolve all visible labels from one location. A drag previews the target
/// without changing the saved locator or starting a series of WebKit jumps.
struct EpubChromePosition {
    let progress: Double
    let page: Int
    let total: Int
    let second: Int?
    let active: EpubTocEntry?
    let chapter: EpubTocChapterPosition?
    let subtitle: String?

    var counter: String {
        epubPositionCounter(page, total: total, second: second)
    }
}

extension EpubReaderScreenState {
    func chromePosition(preview: Float?) -> EpubChromePosition {
        let entries = bookProgress.tocEntries
        let moving = preview != nil || navigationPending || navigator?.scrollJumpPending == true
        let progress = preview.map { Double(clamped($0, 0, 1)) } ?? currentProgress
        let active = entries.activeEpubTocEntry(currentProgress: progress, currentHref: moving ? nil : currentHref)
        let chapter = entries.epubTocChapterPosition(active)
        let subtitle = epubReaderSubtitle(chapterTitle: active?.title, number: chapter?.index)
        let page = moving && pageCount > 0 ? min(pageCount, Int(progress * Double(pageCount)) + 1) : currentPage
        let spread = publication?.model.isEpubReflowableSpread(preferences.layoutMode) == true
        let second = secondSpreadPage.flatMap { !moving && spread && !framePage.isSecondColumnBlank
            && page > 0 && $0 > page && $0 <= pageCount ? $0 : nil }
        let fraction = !moving && !continuousReading
            ? epubDockProgress(progress: progress, position: epubLastVisiblePage(page, total: pageCount, second: second),
                               pageCount: pageCount) : progress
        return EpubChromePosition(progress: fraction, page: page, total: pageCount, second: second,
                                  active: active, chapter: chapter, subtitle: subtitle)
    }
}
