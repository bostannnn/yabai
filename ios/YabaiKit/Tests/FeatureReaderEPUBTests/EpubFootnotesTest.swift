import Testing
import Foundation
import CoreModel
import FeatureReaderCore
import YabaiUI
@testable import FeatureReaderEPUB

struct EpubFootnotesTest {
    private func page(_ body: String) -> String {
        ##"""
        <?xml version="1.0" encoding="utf-8"?>
        <!DOCTYPE html>
        <html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops"><head><title>t</title></head>
        <body>\##(body)</body></html>
        """##
    }
    @Test("contents, chapter and notes-section targets navigate")
    func test1() throws {
        let chapter = page(##"<section id="ch5"><h1 id="start">Chapter Five</h1><p>1. It was a dark night.</p></section>"##)
        #expect(extractEpubNoteText(chapter, targetId: "ch5") == nil)
        #expect(extractEpubNoteText(chapter, targetId: "start") == nil)
        let notesChapter = page(##"<section id="notes" epub:type="footnotes"><h1>Notes</h1><p id="n1">1. A long enough note.</p></section>"##)
        #expect(extractEpubNoteText(notesChapter, targetId: "notes") == nil)
        let body = page(##"<p id="para3">Just a paragraph of body text.</p><p>A claim<sup id="ref12">12</sup>, more text.</p>"##)
        #expect(extractEpubNoteText(body, targetId: "para3") == nil)
        #expect(extractEpubNoteText(body, targetId: "ref12") == nil)
    }
    @Test("marked, numbered and marker-led notes are shown")
    func test2() throws {
        let marked = page(##"<p>Text<a href="#fn1">1</a>.</p><aside epub:type="footnote" id="fn1"><p>The marked note.</p></aside>"##)
        #expect(extractEpubNoteText(marked, targetId: "fn1") == "The marked note.")
        let markedById = page(##"<p id="source-a" role="doc-endnote">Source:&nbsp;the archive.</p>"##)
        #expect(extractEpubNoteText(markedById, targetId: "source-a") == "Source: the archive.")
        #expect(extractEpubNoteText(page(##"<ol><li id="n12">A plain endnote in a numbered list.</li></ol>"##), targetId: "n12") == "A plain endnote in a numbered list.")
        #expect(extractEpubNoteText(page(##"<p id="x7">7. The source is the 1923 archive.</p>"##), targetId: "x7") == "7. The source is the 1923 archive.")
    }
    @Test("calibre references and star notes are shown, their back-links navigate")
    func test3() throws {
        let chapter = page(##"""
        <p>A study.<sup><a id="fm1ref1"></a><a href="../Text/part0005.html#ref1fm1">1</a></sup></p>
                       <h3>References</h3>
                       <p class="ref-entry"><span><a id="ref1fm1"></a><a href="#fm1ref1">1.</a> Antonuccio, D. O. (1995).</span></p>
        """##)
        #expect(extractEpubNoteText(chapter, targetId: "ref1fm1") == "1. Antonuccio, D. O. (1995).")
        #expect(extractEpubNoteText(chapter, targetId: "fm1ref1") == nil)
        let star = page(##"<p class="source1"><span><a id="fn1fm1"></a><a href="#fm1fn1">*</a>No current treatment is a panacea.</span></p>"##)
        #expect(extractEpubNoteText(star, targetId: "fn1fm1") == "*No current treatment is a panacea.")
        #expect(extractEpubNoteText(page(##"<p id="intro">3D printing changed the workshop.</p>"##), targetId: "intro") == nil)
    }
    @Test("web links open in another app and other schemes are ignored")
    @MainActor func test4() async {
        var opened: [String] = []
        for url in ["https://example.com/note", "http://example.com", "mailto:reader@example.com"] {
            #expect(await openEpubExternalLink(url, opener: { opened.append($0.absoluteString); return true }))
        }
        for url in ["javascript:alert(1)", "file:///private/book.epub", "custom:book"] {
            #expect(await openEpubExternalLink(url, opener: { opened.append($0.absoluteString); return true }) == false)
        }
        #expect(opened == ["https://example.com/note", "http://example.com", "mailto:reader@example.com"])
    }
}
