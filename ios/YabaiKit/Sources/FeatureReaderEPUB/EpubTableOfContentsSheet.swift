import CoreModel

func epubTocSubtitle(bookTitle: String, chapterCount: Int) -> String {
    var parts = [trimmed(bookTitle)].filter { !$0.isEmpty }
    if chapterCount != 0 { parts.append(chapterCount == 1 ? "1 chapter" : "\(chapterCount) chapters") }
    return parts.joined(separator: " · ")
}
func epubTocThroughLabel(_ fraction: Float) throws -> String { "\(try epubRoundToInt(Double(clamped(fraction, 0, 1) * 100)))% through" }
func tocRowIndent(_ depth: Int) -> Float { Float(max(depth, 0) * 22) }
let EpubTocRowHeight: Float = 48
let EpubTocRowsAboveActive = 2
let EpubTocSheetTag = "epub-toc-sheet"
