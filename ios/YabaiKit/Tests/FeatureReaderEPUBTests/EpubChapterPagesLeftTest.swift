import Testing
import Foundation
import CoreModel
import FeatureReaderCore
import YabaiUI
@testable import FeatureReaderEPUB

struct EpubChapterPagesLeftTest {
    private let files = [EpubResourcePositions(firstPosition: 1, count: 10), EpubResourcePositions(firstPosition: 11, count: 20), EpubResourcePositions(firstPosition: 31, count: 10)]
    private func pagesLeft(pageIndex: Int, totalPages: Int, position: Int, chapterEnd: Int) throws -> Int? {
        try epubChapterPagesLeft(resourcePage: .init(pageIndex: pageIndex, totalPages: totalPages), resource: files.epubResourceAt(position), currentPosition: position, chapterEndPosition: chapterEnd)
    }
    private func entry(_ id: String, _ href: String, position: Int, depth: Int = 0) -> EpubTocEntry {
        EpubTocEntry(id: id, title: id, depth: depth, href: href, progression: Double(position - 1) / 40, position: position, link: EpubLink(href: href, title: id))
    }
    @Test("a chapter that is the open file counts its own pages exactly")
    func test1() throws {
        #expect(try pagesLeft(pageIndex: 2, totalPages: 8, position: 3, chapterEnd: 11) == 5)
        #expect(try pagesLeft(pageIndex: 7, totalPages: 8, position: 10, chapterEnd: 11) == 0)
    }
    @Test("a chapter's later files are estimated at the open file's pages per position")
    func test2() throws {
        #expect(try pagesLeft(pageIndex: 0, totalPages: 4, position: 1, chapterEnd: 31) == 3 + 8)
    }
    @Test("a chapter ending inside the open file counts up to it, never past the file")
    func test3() throws {
        #expect(try pagesLeft(pageIndex: 2, totalPages: 10, position: 3, chapterEnd: 7) == 3)
        #expect(try pagesLeft(pageIndex: 6, totalPages: 10, position: 7, chapterEnd: 7) == 0)
    }
    @Test("nothing until the file's pages are known or the position is in the file")
    func test4() throws {
        #expect(try epubChapterPagesLeft(resourcePage: .init(pageIndex: 0, totalPages: nil), resource: files[0], currentPosition: 1, chapterEndPosition: 11) == nil)
        #expect(try epubChapterPagesLeft(resourcePage: .init(pageIndex: -1, totalPages: 8), resource: files[0], currentPosition: 1, chapterEndPosition: 11) == nil)
        #expect(try epubChapterPagesLeft(resourcePage: .init(pageIndex: 0, totalPages: 8), resource: files[0], currentPosition: 12, chapterEndPosition: 11) == nil)
        #expect(try epubChapterPagesLeft(resourcePage: .init(pageIndex: 0, totalPages: 8), resource: files[0], currentPosition: 1, chapterEndPosition: nil) == nil)
    }
    @Test("the file is the one whose positions hold the page")
    func test5() throws {
        #expect(files.epubResourceAt(11) == files[1])
        #expect(files.epubResourceAt(30) == files[1])
        #expect(files.epubResourceAt(41) == nil)
    }
    @Test("a chapter ends where the next one at its level starts, the last at the book's end")
    func test6() throws {
        let entries = [entry("one", "a.xhtml", position: 1), entry("one-a", "b.xhtml", position: 11, depth: 1), entry("two", "c.xhtml", position: 31)]
        #expect(entries.epubChapterEndPosition(currentProgress: 0.4, currentHref: "b.xhtml", pageCount: 40) == 31)
        #expect(entries.epubChapterEndPosition(currentProgress: 0.9, currentHref: "c.xhtml", pageCount: 40) == 41)
        #expect([EpubTocEntry]().epubChapterEndPosition(currentProgress: 0.5, currentHref: "a.xhtml", pageCount: 40) == nil)
    }
    @Test("the corner says how many turns are left, shorter on a phone")
    func test7() throws {
        #expect(epubChapterPagesLeftLabel(6, short: false) == "6 left in chapter")
        #expect(epubChapterPagesLeftLabel(6, short: true) == "6 left")
        #expect(epubChapterPagesLeftLabel(0, short: false) == "End of chapter")
        #expect(epubChapterPagesLeftDescription(1) == "1 page left in the chapter")
    }
}
