import CoreModel

extension Array where Element == EpubTocEntry {
    func epubChapterEndPosition(currentProgress: Double, currentHref: String?, pageCount: Int) -> Int? {
        guard let chapter = epubTocChapterEntry(activeEpubTocEntry(currentProgress: currentProgress, currentHref: currentHref)),
            let start = chapter.position, let index = firstIndex(where: { textEquals($0.id, chapter.id) }) else { return nil }
        let next = dropFirst(index + 1).first { $0.depth <= chapter.depth && ($0.position ?? start) > start }
        return next?.position ?? (pageCount >= start ? pageCount + 1 : nil)
    }
}
func epubChapterPagesLeft(resourcePage: EpubResourcePage, resource: EpubResourcePositions?, currentPosition: Int, chapterEndPosition: Int?) throws -> Int? {
    let totalPages = resourcePage.totalPages ?? 0
    guard let file = resource, file.count > 0, currentPosition >= file.firstPosition,
          currentPosition < file.firstPosition + file.count, let chapterEndPosition,
          totalPages > 0, resourcePage.pageIndex >= 0 else { return nil }
    let fileEnd = file.firstPosition + file.count
    let leftInFile = max(totalPages - 1 - resourcePage.pageIndex, 0)
    let pagesPerPosition = Double(totalPages) / Double(file.count)
    if chapterEndPosition >= fileEnd { return leftInFile + (try epubRoundToInt(Double(chapterEndPosition - fileEnd) * pagesPerPosition)) }
    return clamped(try epubRoundToInt(Double(chapterEndPosition - 1 - currentPosition) * pagesPerPosition), 0, leftInFile)
}
extension Array where Element == EpubResourcePositions {
    func epubResourceAt(_ position: Int) -> EpubResourcePositions? { first { position >= $0.firstPosition && position < $0.firstPosition + $0.count } }
}
func epubChapterPagesLeftLabel(_ pagesLeft: Int, short: Bool) -> String {
    pagesLeft <= 0 ? "End of chapter" : (short ? "\(pagesLeft) left" : "\(pagesLeft) left in chapter")
}
func epubChapterPagesLeftDescription(_ pagesLeft: Int) -> String {
    pagesLeft <= 0 ? "Last page of the chapter" : (pagesLeft == 1 ? "1 page left in the chapter" : "\(pagesLeft) pages left in the chapter")
}
let EpubChapterPagesLeftTag = "epub-chapter-pages-left"
