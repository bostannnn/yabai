import Testing
import Foundation
import CoreModel
import FeatureReaderCore
import YabaiUI
@testable import FeatureReaderEPUB

struct EpubRestoredLocatorTest {
    private var publication: EpubPublicationModel { makePublication(["OEBPS/text/foreword.xhtml", "OEBPS/text/part03.xhtml", "OEBPS/text/part06.xhtml"]) }
    private func makePublication(_ hrefs: [String]) -> EpubPublicationModel {
        EpubPublicationModel(readingOrder: hrefs.map { EpubLink(href: $0, mediaType: "application/xhtml+xml") })
    }
    private func hrefLocator(_ href: String) -> EpubLocator { EpubLocator(href: href, mediaType: "application/xhtml+xml") }
    @Test("grimmoryHrefWithAFragmentResolvesToItsResourceAndKeepsTheAnchor")
    func test1() throws {
        let saved = try #require(EpubLocator.fromJSON(#"{"href":"OEBPS/text/part03.xhtml#ch3","type":"application/xhtml+xml","locations":{"fragments":["epubcfi(/6/12!/4/2[ch3]/120/1:0)"],"totalProgression":0.39}}"#))
        let resolved = try #require(publication.resolveEpubRestoredLocator(saved))
        #expect(resolved.href == "OEBPS/text/part03.xhtml")
        #expect(epubFragment(resolved.href) == nil)
        #expect(resolved.locations.fragments == ["ch3", "epubcfi(/6/12!/4/2[ch3]/120/1:0)"])
        #expect(resolved.locations.totalProgression == 0.39)
    }
    @Test("hrefRelativeToThePackageDocumentResolvesByItsPath")
    func test2() throws {
        #expect(publication.resolveEpubRestoredLocator(hrefLocator("text/part06.xhtml"))?.href == "OEBPS/text/part06.xhtml")
    }
    @Test("encodedNonAsciiHrefResolvesAndKeepsItsChapterProgress")
    func test3() throws {
        let cyrillic = makePublication(["OEBPS/Text/%D0%93%D0%BB%D0%B0%D0%B2%D0%B0%203.xhtml"])
        let saved = try #require(EpubLocator.fromJSON(#"{"href":"OEBPS/Text/%D0%93%D0%BB%D0%B0%D0%B2%D0%B0%203.xhtml","type":"application/xhtml+xml","locations":{"progression":0.4,"totalProgression":0.47}}"#))
        let resolved = try #require(cyrillic.resolveEpubRestoredLocator(saved))
        #expect(resolved.href == cyrillic.readingOrder[0].href)
        #expect(resolved.locations.progression == 0.4)
    }
    @Test("readiumsOwnLocatorIsKeptAsItIs")
    func test4() throws {
        let saved = try #require(EpubLocator.fromJSON(#"{"href":"OEBPS/text/part06.xhtml","type":"application/xhtml+xml","locations":{"progression":0.25,"position":98,"totalProgression":0.46}}"#))
        #expect(publication.resolveEpubRestoredLocator(saved) == saved)
    }
    @Test("hrefOutsideTheReadingOrderOrMatchingSeveralResourcesResolvesToNothing")
    func test5() throws {
        let ambiguous = makePublication(["OEBPS/one/chapter.xhtml", "OEBPS/two/chapter.xhtml"])
        #expect(publication.resolveEpubRestoredLocator(hrefLocator("OEBPS/text/missing.xhtml")) == nil)
        #expect(ambiguous.resolveEpubRestoredLocator(hrefLocator("chapter.xhtml")) == nil)
    }
}
