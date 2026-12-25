import Testing
import Foundation
import CoreModel
import FeatureReaderCore
import YabaiUI
@testable import FeatureReaderEPUB

struct EpubTableOfContentsModelTest {
    private func tocEntry(_ id: String, _ title: String, _ href: String, _ progression: Double?, position: Int? = nil, depth: Int = 0) -> EpubTocEntry {
        EpubTocEntry(id: id, title: title, depth: depth, href: href, progression: progression, position: position, link: EpubLink(href: href, title: title))
    }
    @Test("activeEntryPrefersCurrentHrefWhenPresent")
    func test1() throws {
        let entries = [tocEntry("one", "Chapter 1", "https://example.com/chapter-1.xhtml", 0.1), tocEntry("two", "Chapter 2", "https://example.com/chapter-2.xhtml", 0.6)]
        #expect(entries.activeEpubTocEntry(currentProgress: 0.15, currentHref: "https://example.com/chapter-2.xhtml")?.id == "two")
    }
    @Test("activeEntryFallsBackToClosestProgressionWhenHrefMissing")
    func test2() throws {
        let entries = [tocEntry("one", "Chapter 1", "https://example.com/chapter-1.xhtml", 0.1), tocEntry("two", "Chapter 2", "https://example.com/chapter-2.xhtml", 0.55), tocEntry("three", "Chapter 3", "https://example.com/chapter-3.xhtml", 0.82)]
        #expect(entries.activeEpubTocEntry(currentProgress: 0.6, currentHref: nil)?.id == "two")
    }
    @Test("activeEntryReturnsNullWithoutHrefOrProgressionMatch")
    func test3() throws {
        let entries = [tocEntry("one", "Front Matter", "https://example.com/front.xhtml", nil)]
        #expect(entries.activeEpubTocEntry(currentProgress: 0, currentHref: nil) == nil)
    }
    @Test("chapterPositionCountsTopLevelEntriesAndResolvesNestedOnesToTheirChapter")
    func test4() throws {
        let entries = [tocEntry("c1", "Chapter 1", "https://example.com/1.xhtml", 0),
            tocEntry("c1a", "Part a", "https://example.com/1.xhtml", 0.05, depth: 1),
            tocEntry("c2", "Chapter 2", "https://example.com/2.xhtml", 0.3),
            tocEntry("c2a", "Part a", "https://example.com/2.xhtml", 0.35, depth: 1),
            tocEntry("c2b", "Part b", "https://example.com/2.xhtml", 0.4, depth: 2),
            tocEntry("c3", "Chapter 3", "https://example.com/3.xhtml", 0.7)]
        #expect(entries.epubTocChapterPosition(entries[0]) == EpubTocChapterPosition(index: 1, count: 3))
        #expect(entries.epubTocChapterPosition(entries[4]) == EpubTocChapterPosition(index: 2, count: 3))
        #expect(entries.epubTocChapterPosition(entries[5]) == EpubTocChapterPosition(index: 3, count: 3))
        #expect(entries.epubTocChapterPosition(nil) == nil)
        #expect(entries.epubTocChapterPosition(tocEntry("elsewhere", "x", "https://example.com/x.xhtml", 0.9)) == nil)
    }
    @Test("theSavedChapterHasItsTitleAndWhereEveryChapterStarts")
    func test5() throws {
        let entries = [tocEntry("c1", "Arrival", "https://example.com/1.xhtml", 0),
            tocEntry("c2", "Salt and Glass", "https://example.com/2.xhtml", 0.3),
            tocEntry("c2a", "Part a", "https://example.com/2.xhtml", 0.35, depth: 1),
            tocEntry("c3", "Low Tide", "https://example.com/3.xhtml", 0.7)]
        #expect(entries.epubReaderChapterPosition(currentProgress: 0.36, currentHref: nil) == ReaderChapterPosition(index: 2, count: 3, title: "Salt and Glass", starts: [0, 0.3, 0.7]))
        #expect([EpubTocEntry]().epubReaderChapterPosition(currentProgress: 0.5, currentHref: nil) == nil)
    }
    @Test("theStartsAreLeftOutWhenAChapterHasNoPosition")
    func test6() throws {
        let entries = [tocEntry("c1", "One", "https://example.com/1.xhtml", 0), tocEntry("c2", "Two", "https://example.com/2.xhtml", nil), tocEntry("c3", "Three", "https://example.com/3.xhtml", 0.7)]
        let position = entries.epubReaderChapterPosition(currentProgress: 0.8, currentHref: nil)
        #expect(position?.index == 3)
        #expect(position?.title == "Three")
        #expect(position?.starts == [])
    }
    @Test("chaptersAreTheChildrenOfAnEntryThatWrapsMostOfTheContents")
    func test7() throws {
        let chapters = (1...18).map { number in tocEntry("ch\(number)", "Chapter \(number)", "https://example.com/part\(number).xhtml", Double(number) / 20, depth: 1) }
        let entries = [tocEntry("foreword", "Foreword", "https://example.com/foreword.xhtml", 0.01), tocEntry("book", "Book", "https://example.com/part1.xhtml", 0.05)] + chapters + [tocEntry("notes", "Notes", "https://example.com/notes.xhtml", 0.99)]
        #expect(entries.epubTocChapterIndices() == Array(2...19))
        #expect(entries.epubTocChapterPosition(chapters[5]) == EpubTocChapterPosition(index: 6, count: 18))
        #expect(entries.epubTocChapterPosition(entries.first) == nil)
        #expect(entries.epubTocChapterPosition(entries.last) == nil)
    }
    @Test("chaptersStayTopLevelWhenNoEntryWrapsMostOfTheContents")
    func test8() throws {
        var entries: [EpubTocEntry] = []
        for part in 1...3 {
            let start = Double(part) / 4.0
            entries.append(tocEntry("part\(part)", "Part \(part)", "https://example.com/p\(part).xhtml", start))
            for chapter in 1...3 {
                let progress = start + Double(chapter) / 20.0
                entries.append(tocEntry("part\(part)-\(chapter)", "Chapter \(chapter)", "https://example.com/p\(part)-\(chapter).xhtml", progress, depth: 1))
            }
        }
        #expect(entries.epubTocChapterIndices() == [0, 4, 8])
        #expect(entries.epubTocChapterPosition(entries[6]) == EpubTocChapterPosition(index: 2, count: 3))
    }
    @Test("finishedEntriesStartBeforeTheActiveOneAndNeverIncludeIt")
    func test9() throws {
        let first = tocEntry("c1", "Chapter 1", "https://example.com/1.xhtml", 0)
        let active = tocEntry("c2", "Chapter 2", "https://example.com/2.xhtml", 0.3)
        let later = tocEntry("c3", "Chapter 3", "https://example.com/3.xhtml", 0.7)
        let unknown = tocEntry("c4", "Chapter 4", "https://example.com/4.xhtml", nil)
        #expect(first.isEpubTocEntryFinished(active))
        #expect(!active.isEpubTocEntryFinished(active))
        #expect(!later.isEpubTocEntryFinished(active))
        #expect(!unknown.isEpubTocEntryFinished(active))
        #expect(!first.isEpubTocEntryFinished(nil))
        #expect(!first.isEpubTocEntryFinished(unknown))
    }
    @Test("chapterEntryIsTheChapterAroundTheActiveSection")
    func test10() throws {
        let one = tocEntry("one", "Глава 1", "https://example.com/1.xhtml", 0)
        let three = tocEntry("three", "Глава 3", "https://example.com/3.xhtml", 0.4)
        let river = tocEntry("river", "The river", "https://example.com/3b.xhtml", 0.45, depth: 1)
        let four = tocEntry("four", "Глава 4", "https://example.com/4.xhtml", 0.6)
        let entries = [one, three, river, four]
        #expect(entries.epubTocChapterEntry(river)?.title == "Глава 3")
        #expect(entries.epubTocChapterEntry(one)?.title == "Глава 1")
        #expect(entries.epubTocChapterEntry(nil) == nil)
    }
    @Test("entryFractionRunsToTheNextEntryAtItsLevel")
    func test11() throws {
        let three = tocEntry("three", "Chapter 3", "https://example.com/3.xhtml", 0.4)
        let river = tocEntry("river", "The river", "https://example.com/3b.xhtml", 0.45, depth: 1)
        let four = tocEntry("four", "Chapter 4", "https://example.com/4.xhtml", 0.6)
        let entries = [three, river, four]
        #expect(abs(try #require(entries.epubTocEntryFraction(three, currentProgress: 0.48)) - 0.4) < 0.001)
        #expect(abs(try #require(entries.epubTocEntryFraction(four, currentProgress: 0.8)) - 0.5) < 0.001)
        #expect(try epubTocThroughLabel(0.4) == "40% through")
    }
    @Test("labelsForTheBarsAndThePanel")
    func test12() throws {
        #expect(epubReaderSubtitle(chapterTitle: "Harbour", number: 3) == "Chapter 3 · Harbour")
        #expect(epubReaderSubtitle(chapterTitle: "Глава 3", number: nil) == "Глава 3")
        #expect(epubReaderSubtitle(chapterTitle: " ", number: nil) == nil)
        #expect(epubReaderSubtitle(chapterTitle: "Chapter 5 · What the Ferrymen Said", number: 5) == "Chapter 5 · What the Ferrymen Said")
        #expect(epubReaderSubtitle(chapterTitle: "Chapter Five", number: 5) == "Chapter Five")
        #expect(epubReaderSubtitle(chapterTitle: "5. Salt", number: 7) == "5. Salt")
        #expect(epubReaderSubtitle(chapterTitle: "1984", number: 2) == "Chapter 2 · 1984")
        #expect(epubReaderSubtitle(chapterTitle: "5th Avenue", number: 2) == "Chapter 2 · 5th Avenue")
        #expect(epubReaderSubtitle(chapterTitle: "  cHaPtEr 4 ", number: 4) == "cHaPtEr 4")
        #expect(epubReaderSubtitle(chapterTitle: nil, number: 2) == "Chapter 2")
        #expect(buildEpubDockPositionLabel(position: 37, pageCount: 412) == "p. 37 / 412")
        #expect(buildEpubDockPositionLabel(position: 0, pageCount: 412) == "412 pages")
        #expect(epubTocSubtitle(bookTitle: "A Short History of Rain", chapterCount: 6) == "A Short History of Rain · 6 chapters")
        #expect(epubTocSubtitle(bookTitle: "", chapterCount: 1) == "1 chapter")
    }
}
