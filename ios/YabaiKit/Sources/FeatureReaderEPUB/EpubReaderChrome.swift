import CoreModel

func epubReaderSubtitle(chapterTitle: String?, author: String?) -> String? {
    let text = [chapterTitle, author].compactMap { $0.map(trimmed) }.filter { !$0.isEmpty }.joined(separator: " · ")
    return text.isEmpty ? nil : text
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
        guard page > 0 else { return total > 0 ? "\(total) pages" : "" }
        let range = second.map { "\(page)–\($0)" } ?? String(page)
        return total > 0 ? "\(range) / \(total)" : range
    }
}

extension EpubReaderScreenState {
    func chromePosition(preview: Float?) -> EpubChromePosition {
        let entries = bookProgress.tocEntries
        let moving = preview != nil || navigationPending || navigator?.scrollJumpPending == true
        let progress = preview.map { Double(clamped($0, 0, 1)) } ?? currentProgress
        let active = entries.activeEpubTocEntry(currentProgress: progress, currentHref: moving ? nil : currentHref)
        let chapter = entries.epubTocChapterPosition(active)
        let title = active?.title
        let subtitle = chapter.map { position in
            let ordinal = "Chapter \(position.index)"
            return title.flatMap { $0 == ordinal ? nil : "\(ordinal) · \($0)" } ?? ordinal
        } ?? epubReaderSubtitle(chapterTitle: title, author: title == nil ? item.bookMetadata?.primaryAuthor() : nil)
        let page = moving && pageCount > 0 ? min(pageCount, Int(progress * Double(pageCount)) + 1) : currentPage
        let spread = publication?.model.isEpubReflowableSpread(preferences.layoutMode) == true
        let second = secondSpreadPage.flatMap { !moving && spread && !framePage.isSecondColumnBlank
            && page > 0 && $0 > page && $0 <= pageCount ? $0 : nil }
        let fraction = !moving && !continuousReading
            ? epubDockProgress(progress: progress, position: page, pageCount: pageCount) : progress
        return EpubChromePosition(progress: fraction, page: page, total: pageCount, second: second,
                                  active: active, chapter: chapter, subtitle: subtitle)
    }
}
