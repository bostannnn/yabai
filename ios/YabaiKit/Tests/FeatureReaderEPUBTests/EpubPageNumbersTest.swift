import Testing
import Foundation
import CoreModel
import FeatureReaderCore
import YabaiUI
@testable import FeatureReaderEPUB

struct EpubPageNumbersTest {
    private let chapter = EpubResourcePositions(firstPosition: 101, count: 10)
    private func locator(_ progression: Double, _ position: Int?) -> EpubLocator {
        EpubLocator(href: "OEBPS/text/chapter.xhtml", mediaType: "application/xhtml+xml", locations: .init(progression: progression, position: position))
    }
    @Test("secondPageIsNumberedTheWayReadiumNumbersAColumn")
    func test1() throws {
        #expect(epubSecondSpreadPage(locator: locator(0, 101), resourcePage: .init(pageIndex: 0, totalPages: 3), resource: chapter) == 103)
        #expect(epubSecondSpreadPage(locator: locator(1.0 / 3, 104), resourcePage: .init(pageIndex: 1, totalPages: 3), resource: chapter) == 106)
    }
    @Test("secondPageStaysInsideItsChapter")
    func test2() throws {
        #expect(epubSecondSpreadPage(locator: locator(0.8, 109), resourcePage: .init(pageIndex: 1, totalPages: 2), resource: chapter) == 110)
    }
    @Test("blankSecondColumnHasNoNumber")
    func test3() throws {
        #expect(epubSecondSpreadPage(locator: locator(2.0 / 3, 107), resourcePage: .init(pageIndex: 2, totalPages: 3, isSecondColumnBlank: true), resource: chapter) == nil)
    }
    @Test("secondPageNeedsReadiumsOwnPositionAndThePageCount")
    func test4() throws {
        #expect(epubSecondSpreadPage(locator: locator(0, nil), resourcePage: .init(pageIndex: 0, totalPages: 3), resource: chapter) == nil)
        #expect(epubSecondSpreadPage(locator: locator(0, 101), resourcePage: .init(pageIndex: 0, totalPages: nil), resource: chapter) == nil)
        #expect(epubSecondSpreadPage(locator: locator(0, 101), resourcePage: .init(pageIndex: 0, totalPages: 3), resource: nil) == nil)
    }
    @Test("singlePageShowsOneNumberInTheMiddle")
    func test5() throws {
        #expect(buildEpubPageNumbers(currentPage: 37, pageCount: 412, isSpread: false, isRightToLeft: false, secondSpreadPage: 38) == [ReaderPageNumber(label: "37 / 412", centerFraction: 0.5)])
    }
    @Test("spreadShowsANumberUnderEachPage")
    func test6() throws {
        #expect(buildEpubPageNumbers(currentPage: 37, pageCount: 412, isSpread: true, isRightToLeft: false, secondSpreadPage: 38) == [ReaderPageNumber(label: "37 / 412", centerFraction: 0.25), ReaderPageNumber(label: "38 / 412", centerFraction: 0.75)])
    }
    @Test("rightToLeftSpreadStartsOnTheRightPage")
    func test7() throws {
        #expect(buildEpubPageNumbers(currentPage: 37, pageCount: 412, isSpread: true, isRightToLeft: true, secondSpreadPage: 38) == [ReaderPageNumber(label: "37 / 412", centerFraction: 0.75), ReaderPageNumber(label: "38 / 412", centerFraction: 0.25)])
    }
    @Test("spreadEndingOnABlankPageNumbersOnlyThePageWithText")
    func test8() throws {
        #expect(buildEpubPageNumbers(currentPage: 40, pageCount: 412, isSpread: true, isRightToLeft: false, secondSpreadPage: nil) == [ReaderPageNumber(label: "40 / 412", centerFraction: 0.25)])
    }
    @Test("noNumbersUntilThePageCountIsKnown")
    func test9() throws {
        #expect(buildEpubPageNumbers(currentPage: 37, pageCount: 0, isSpread: false, isRightToLeft: false, secondSpreadPage: nil).isEmpty)
        #expect(buildEpubPageNumbers(currentPage: 0, pageCount: 412, isSpread: false, isRightToLeft: false, secondSpreadPage: nil).isEmpty)
    }
    @Test("fixedLayoutSpreadShowsOneNumberInTheMiddle")
    func test10() throws {
        let fixed = EpubPublicationModel(readingOrder: [EpubLink(href: "OEBPS/text/chapter.xhtml", mediaType: "application/xhtml+xml")], metadata: .init(layout: .FIXED))
        #expect(fixed.buildEpubPageNumbers(currentPage: 5, pageCount: 40, layoutMode: .DoublePage, secondSpreadPage: 6) == [ReaderPageNumber(label: "5 / 40", centerFraction: 0.5)])
    }
    @Test("bookReadingRightToLeftPutsItsFirstPageOnTheRight")
    func test11() throws {
        let rtl = EpubPublicationModel(readingOrder: [EpubLink(href: "OEBPS/text/chapter.xhtml", mediaType: "application/xhtml+xml")], metadata: .init(readingProgression: .RTL))
        #expect(rtl.buildEpubPageNumbers(currentPage: 5, pageCount: 40, layoutMode: .DoublePage, secondSpreadPage: 6) == [ReaderPageNumber(label: "5 / 40", centerFraction: 0.75), ReaderPageNumber(label: "6 / 40", centerFraction: 0.25)])
    }
    @Test("resourcePositionsKeepEachChaptersFirstPositionAndCount")
    func test12() throws {
        let positions = [[locator(0, 1), locator(0.5, 2)], [locator(0, 3)], []]
        #expect(positions.toEpubResourcePositions() == [EpubResourcePositions(firstPosition: 1, count: 2), EpubResourcePositions(firstPosition: 3, count: 1), EpubResourcePositions(firstPosition: 0, count: 0)])
    }
}
