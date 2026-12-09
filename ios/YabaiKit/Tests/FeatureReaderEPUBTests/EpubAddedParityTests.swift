import Testing
import Foundation
import CoreModel
import FeatureReaderCore
@testable import FeatureReaderEPUB

struct EpubAddedParityTests {
    @Test("Added: Kotlin locator JSON decode and ordered session encoding")
    func addedLocatorJSON() throws {
        let strings = [
            #"{"href":"OEBPS/text/part03.xhtml#ch3","type":"application/xhtml+xml","locations":{"fragments":["epubcfi(/6/12!/4/2[ch3]/120/1:0)"],"totalProgression":0.39}}"#,
            #"{"href":"OEBPS/Text/%D0%93%D0%BB%D0%B0%D0%B2%D0%B0%203.xhtml","type":"application/xhtml+xml","locations":{"progression":0.4,"totalProgression":0.47}}"#,
            #"{"href":"OEBPS/text/part06.xhtml","type":"application/xhtml+xml","locations":{"progression":0.25,"position":98,"totalProgression":0.46}}"#,
            #"{"href":"chapter-3.xhtml","type":"application/xhtml+xml","locations":{"position":40}}"#
        ]
        for json in strings {
            let locator = try JSONDecoder().decode(EpubLocator.self, from: Data(json.utf8))
            // JSONObject escapes /; everything else (order and numeric spelling) is pinned.
            #expect(try locator.jsonString() == json.replacingOccurrences(of: "/", with: "\\/", options: .literal))
            let encoded = try JSONEncoder().encode(locator)
            #expect(try JSONDecoder().decode(EpubLocator.self, from: encoded) == locator)
        }
        let rich = EpubLocator(href: "a.xhtml", mediaType: "application/xhtml+xml", title: "A", locations: .init(fragments: ["p"], progression: 0, position: 1, totalProgression: 1), text: .init(before: "before", highlight: "word", after: "after"))
        #expect(try rich.jsonString() == #"{"href":"a.xhtml","type":"application\/xhtml+xml","title":"A","locations":{"fragments":["p"],"progression":0,"position":1,"totalProgression":1},"text":{"before":"before","highlight":"word","after":"after"}}"#)
    }
    @Test("Added: unknown locator locations survive decode, index addition and encode")
    func addedUnknownLocations() throws {
        let source = ##"{"href":"a.xhtml","type":"application/xhtml+xml","locations":{"cssSelector":"#note","custom":{"key":[true,null,"value",2.5]},"readingOrderIndex":3,"largeInteger":9223372036854775807},"text":{"before":"x","highlight":"y","after":"z"}}"##
        let locator = try #require(EpubLocator.fromJSON(source))
        let saved = locator.withReadingOrderIndex(4)
        let restored = try #require(EpubLocator.fromJSON(saved.jsonString()))
        #expect(restored == saved)
        #expect(restored.locations.otherLocations["largeInteger"] == .integer(Int64.max))
        #expect(try restored.jsonString().contains("9223372036854775807"))
        #expect(restored.locations.otherLocations["cssSelector"] == .string("#note"))
        #expect(restored.locations.otherLocations["custom"] == locator.locations.otherLocations["custom"])
        #expect(try epubReadingOrderIndexOf(restored.jsonString()) == 4)
        #expect(restored.text == EpubLocator.Text(before: "x", highlight: "y", after: "z"))
        #expect(locator.withReadingOrderIndex(-1) == locator)
        #expect(locator.withReadingOrderIndex(nil) == locator)
    }
    @Test("Added: footnote converter drops inline tags and decodes common and numeric entities")
    func addedFootnoteEntities() {
        #expect(htmlFootnoteToPlainText("<b>Bold</b> <i>italic</i> &amp; &lt; &gt; &quot; &apos; &nbsp; &mdash; &ndash; &hellip; &#65; &#x42;.") == "Bold italic & < > \" '   — – … A B.")
    }
    @Test("Added: footnote converter br is a newline")
    func addedFootnoteBR() { #expect(htmlFootnoteToPlainText("one<br>two<br/>three") == "one\ntwo\nthree") }
    @Test("Added: footnote converter compact block boundaries")
    func addedFootnoteBlocks() {
        for tag in ["p", "div", "li", "blockquote", "h1", "h2", "h3", "h4", "h5", "h6"] {
            #expect(htmlFootnoteToPlainText("<\(tag)>one</\(tag)><\(tag)>two</\(tag)>") == "one\ntwo")
        }
    }
    @Test("Added: footnote converter collapses text whitespace, caps blank lines and trims")
    func addedFootnoteWhitespace() {
        #expect(htmlFootnoteToPlainText(" \n one \t  two\n three  ") == "one two three")
        #expect(htmlFootnoteToPlainText("one<br><br><br><br>two") == "one\n\ntwo")
    }
    @Test("Added: internal DOCTYPE subset fails DOM and reaches numbered-note fallback")
    func addedDoctypeFallback() {
        let html = #"<!DOCTYPE html [<!ENTITY x "do not expand">]><html><body><p id="fn12">12. A &amp; B.</p></body></html>"#
        #expect(epubParseDocument(html) == nil)
        #expect(extractNoteTextFromDocument(html, targetId: "fn12") == nil)
        #expect(extractEpubNoteText(html, targetId: "fn12") == "12. A & B.")
    }
    @Test("Added: XML qualified xml:id and epub:type, descendant text and fallback limits")
    func addedXML() {
        let html = #"<html xmlns:epub="http://www.idpf.org/2007/ops"><body><aside epub:type="footnote" xml:id="target"><b>One</b><i>two</i></aside></body></html>"#
        #expect(extractEpubNoteText(html, targetId: "target") == "Onetwo")
        #expect(extractEpubNoteText("<p id='fn1'>" + String(repeating: "a", count: 4_001), targetId: "fn1") == nil)
        #expect(extractEpubNoteText("<p id='fn1'>abc</p>", targetId: "fn1") == nil)
        #expect(extractEpubNoteText("<p id='fn1ref'>Body paragraph.</p>", targetId: "fn1ref") == nil)
    }
    @Test("Added: resource comparisons and reading order preserve percent escapes and ignore fragments")
    func addedResources() {
        #expect(isSameEpubResource("Text/a%20b.xhtml#one", "Text/a%20b.xhtml#two"))
        #expect(!isSameEpubResource("Text/a%20b.xhtml", "Text/a b.xhtml"))
        #expect(!isSameEpubResource("Text/%2f.xhtml", "Text/%2F.xhtml"))
        let model = EpubPublicationModel(readingOrder: [EpubLink(href: "Text/a%20b.xhtml#first"), EpubLink(href: "Text/c.xhtml")])
        #expect(model.readingOrderIndexOf(.init(href: "Text/a%20b.xhtml#second", mediaType: "application/xhtml+xml")) == 0)
        #expect(model.readingOrderIndexOf(.init(href: "Text/a b.xhtml", mediaType: "application/xhtml+xml")) == nil)
        #expect(model.readingOrderPositionFor(.init(href: "Text/c.xhtml#p", mediaType: "application/xhtml+xml")) == 2)
    }
    @Test("Added: percent and font-size rounding boundaries use Kotlin and Java rules")
    func addedRounding() throws {
        #expect(try buildEpubPercentLabel(0.124999) == "12%")
        #expect(try buildEpubPercentLabel(0.125) == "13%")
        #expect(try buildEpubPercentLabel(0.995) == "100%")
        #expect(try epubTocThroughLabel(0.125) == "13% through")
        let locale = Locale(identifier: "en_US")
        #expect(formatEpubFontSizeValue(1.124999, locale: locale) == "112%")
        #expect(formatEpubFontSizeValue(1.125, locale: locale) == "113%")
        #expect(formatEpubFontSizeValue(1.005, locale: locale) == "100%")
        #expect(formatEpubLineHeight(1.25, locale: locale) == "1.3×")
        #expect(formatEpubLineHeight(1.5, locale: Locale(identifier: "de_DE")) == "1,5×")
        #expect(throws: EpubModelError.self) { try buildEpubPercentLabel(.nan) }
        #expect(throws: EpubModelError.self) { try snapEpubLineHeight(.nan) }
        #expect(throws: EpubModelError.self) { try [EpubStep]().nearest(1) }
    }
    @Test("Added: publication seams supply TOC metadata, positions and progression fallback")
    func addedSeams() throws {
        let first = EpubLink(href: "a.xhtml", mediaType: "application/xhtml+xml", title: "A")
        let second = EpubLink(href: "b.xhtml", mediaType: "application/xhtml+xml", title: "B")
        let child = EpubLink(href: "b.xhtml#part", title: " ")
        var tocSecond = second; tocSecond.children = [child]
        let a = EpubLocator(href: "a.xhtml", mediaType: "application/xhtml+xml", locations: .init(progression: 0, position: 1, totalProgression: 0))
        let b = EpubLocator(href: "b.xhtml", mediaType: "application/xhtml+xml", locations: .init(progression: 0, position: 3, totalProgression: 0.5))
        let target = b.copy { $0.locations.totalProgression = 0.75; $0.locations.progression = 0.5 }
        let model = EpubPublicationModel(readingOrder: [first, second], tableOfContents: [first, tocSecond], positionsByReadingOrder: [[a, a.copy { $0.locations.position = 2 }], [b]],
            linkLocators: [.init(link: first, locator: a), .init(link: second, locator: b)], progressionLocators: [.init(progression: 0.75, locator: target)])
        let progress = model.buildEpubBookProgress()
        #expect(progress.pageCount == 3)
        #expect(progress.chapterMarks == [0.5])
        #expect(progress.resourcePositions == [.init(firstPosition: 1, count: 2), .init(firstPosition: 3, count: 1)])
        #expect(progress.tocEntries.map(\.title) == ["A", "B", "Section 1"])
        #expect(progress.tocEntries.map(\.depth) == [0, 0, 1])
        #expect(progress.tocEntries.map(\.position) == [1, 3, 3])
        #expect(progress.tocEntries[2].id == "1.0:b.xhtml:Section 1")
        #expect(ReaderProgressSnapshot(itemId: "b", locatorType: .PAGE, page: 1).toReadingOrderStartLocator(model) == b)
        #expect(ReaderProgressSnapshot(itemId: "b", locatorType: .PAGE, page: 1, isFinished: true).toReadingOrderStartLocator(model) == nil)
        #expect(ReaderProgressSnapshot(itemId: "b", locatorType: .CFI, percent: 0.75).toProgressionFallbackLocator(model) == target)
        #expect(EpubPublicationModel(readingOrder: [first, second]).buildEpubBookProgress().pageCount == 2)
        #expect(try buildCurrentReaderLocator(locator: nil, page: 4, percent: 2) == ReaderLocator(locatorType: .CFI, page: 4, percent: 1))
        #expect(try buildCurrentReaderLocator(locator: a, page: 4, percent: 2).percent == 0)
        #expect(defaultEpubLayoutMode(true) == .DoublePage)
        #expect(defaultEpubLayoutMode(false) == .SinglePage)
        #expect(applyEpubViewportPadding(publication: .init(metadata: .init(layout: .FIXED)), paddingPx: 20, textScale: 1) == nil)
    }
    @Test("Added: locator and note string identities retain Kotlin UTF-16 distinctions")
    func addedLiteralIdentity() {
        let composed = "caf\u{e9}"
        let decomposed = "cafe\u{301}"
        #expect(EpubLocator(href: composed + ".xhtml", mediaType: "application/xhtml+xml") != EpubLocator(href: decomposed + ".xhtml", mediaType: "application/xhtml+xml"))
        #expect(EpubLocator.Locations(fragments: [composed]) != EpubLocator.Locations(fragments: [decomposed]))
        #expect(EpubLocator.Text(highlight: composed) != EpubLocator.Text(highlight: decomposed))
        #expect(EpubFootnoteContent(body: composed) != EpubFootnoteContent(body: decomposed))
        #expect(!isSameEpubResource(composed + ".xhtml#note", decomposed + ".xhtml#note"))
    }

}
