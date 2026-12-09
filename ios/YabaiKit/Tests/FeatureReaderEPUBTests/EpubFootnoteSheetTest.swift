import Testing
import Foundation
import CoreModel
import FeatureReaderCore
import YabaiUI
@testable import FeatureReaderEPUB

struct EpubFootnoteSheetTest {

    @Test("a numbered note is headed with its number and read without it")
    func test1() throws {
        let heading = epubFootnoteHeading("12. The ferry to Kessel stopped running in 1974.")
        #expect(heading.title == "Note 12")
        #expect(heading.text == "The ferry to Kessel stopped running in 1974.")
    }
    @Test("bracketed numbers count as the note's mark")
    func test2() throws {
        #expect(epubFootnoteHeading("[3] See the map.") == EpubFootnoteHeading(title: "Note 3", text: "See the map."))
    }
    @Test("a note without a number keeps its text as it is")
    func test3() throws {
        #expect(epubFootnoteHeading("* Translated by the author.") == EpubFootnoteHeading(title: "Note", text: "* Translated by the author."))
        #expect(epubFootnoteHeading("  In 1974 the bridge opened. ") == EpubFootnoteHeading(title: "Note", text: "In 1974 the bridge opened."))
    }
    @Test("a note in another file of the book is an endnote, whatever the anchors")
    func test4() throws {
        #expect(isSameEpubResource("OEBPS/chapter-1.xhtml#fn12", "OEBPS/chapter-1.xhtml"))
        #expect(!isSameEpubResource("OEBPS/notes.xhtml#n12", "OEBPS/chapter-1.xhtml"))
    }
    @Test("the way back names the page it returns to")
    func test5() throws {
        #expect(epubNoteReturnLabel(4) == "Back to page 4")
        #expect(epubNoteReturnLabel(0) == "Back to where you were")
    }
}
