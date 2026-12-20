import CoreModel

struct EpubFootnoteContent: Hashable, Sendable {
    var body: String
    var endnoteLink: EpubLink? = nil
    static func == (a: Self, b: Self) -> Bool { textEquals(a.body, b.body) && a.endnoteLink == b.endnoteLink }
    func hash(into h: inout Hasher) { h.combine(textKey(body)); h.combine(endnoteLink) }
}
/// A font choice; the screen resolves its native font using the reader's font assets.
struct EpubFootnoteType: Hashable, Sendable {
    var fontFamily: EpubReaderFontFamily
    var fontSize: Double
    var lineHeight: Double
}
let EpubBaseTextSize = 16.0
let EpubFootnoteSheetTag = "epub-footnote-sheet"
