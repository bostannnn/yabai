import FeatureReaderCore
import SwiftUI
import Testing
@testable import YabaiUI
@testable import FeatureReaderEPUB

/// The chapter in the reader's progress: how much of it is left under the page, and where chapters start on the slider.
@MainActor struct EpubChapterReturnTests {
    private func line(_ screen: EpubReaderScreenState, _ layout: EpubReaderLayoutMode = .SinglePage) -> String? {
        guard let model = screen.publication?.model else { return nil }
        return EpubPageFrameLabels(publication: model, bookTitle: "", progress: screen.bookProgress,
            location: screen.frameLocation, layoutMode: layout, pageColor: .Paper, stripHeight: 40, sideStrip: 0).line
    }

    /// Two chapters, each a file: positions 1 to 9 on nine pages, position 10 on four.
    private func book() throws -> EpubScreenHarness {
        let h = try EpubScreenHarness()
        h.book.model.tableOfContents = [.init(href: "chapter.xhtml", title: "One"), .init(href: "notes.xhtml", title: "Two")]
        h.screen.bookProgress = h.book.model.buildEpubBookProgress()
        return h
    }

    @Test func theLineCountsTheChapterAndScrollHasNone() throws {
        let h = try book(); defer { h.close() }
        try h.screen.acceptLocation(.init(locator: epubScreenLocator(4), page: .init(pageIndex: 3, totalPages: 9), isAtBookEnd: false))
        #expect(line(h.screen) == "4 / 10\u{2003} · \u{2003}5 left in chapter")
        #expect(line(h.screen, .Scroll) == nil)
        try h.screen.acceptLocation(.init(locator: epubScreenLocator(9), page: .init(pageIndex: 8, totalPages: 9), isAtBookEnd: false))
        #expect(line(h.screen) == "9 / 10\u{2003} · \u{2003}End of chapter")
        // Not measured yet: the book's rest.
        try h.screen.acceptLocation(.init(locator: epubScreenLocator(4), page: .init(pageIndex: 0, totalPages: nil), isAtBookEnd: false))
        #expect(line(h.screen) == "4 / 10\u{2003} · \u{2003}6 left")
    }

    @Test func aTapTurnShowsTheNewChapterWithItsOwnPage() async throws {
        let h = try book(); defer { h.close() }
        h.screen.editPreferences { $0.pageTurnStyle = .Curl }
        try h.screen.acceptLocation(.init(locator: epubScreenLocator(9), page: .init(pageIndex: 8, totalPages: 9), isAtBookEnd: false))
        h.navigator.currentLocation = epubScreenLocator(9)
        h.navigator.onTurn = { [navigator = h.navigator, weak screen = h.screen] _ in
            let next = epubScreenLocator(10, href: "notes.xhtml")
            navigator.currentLocation = next
            try screen?.acceptLocation(.init(locator: next, page: .init(pageIndex: 0, totalPages: 4), isAtBookEnd: false))
            return true
        }
        let turn = Task { try await h.screen.tap(x: 392, width: 393) }
        var seen: [String] = []
        try await h.frames {
            if let now = line(h.screen), now != seen.last { seen.append(now) }
            return h.screen.currentPage == 10 && h.screen.curl.session == nil
        }
        try await turn.value
        #expect(seen == ["9 / 10\u{2003} · \u{2003}End of chapter", "10 / 10\u{2003} · \u{2003}3 left in chapter"])
        #expect(h.screen.incoming == nil)
    }

    @Test func chapterMarksReachTheSlider() throws {
        let h = try book(); defer { h.close() }
        #expect(h.screen.bookProgress.chapterMarks == [0.9])
        var tree = ""
        dump(EpubReaderChrome(screen: h.screen).slider.body, to: &tree, maxDepth: 12, maxItems: 400)
        #expect(tree.contains("0.9"))
    }

    @Test func denseChaptersAreThinnedAndTheEndsStayFree() {
        let reach = LoopReaderProgress.knobReach
        let width = 100 + 2 * reach
        #expect(LoopReaderProgress.ticks([0.25, 0.5], width: width) == [reach + 25, reach + 50])
        // Too near to the start, to the one before, to the end.
        #expect(LoopReaderProgress.ticks([0.02, 0.5, 0.53, 0.56, 0.98], width: width).map { ($0 - reach).rounded() } == [50, 56])
        let many = LoopReaderProgress.ticks((1..<400).map { Float($0) / 400 }, width: width)
        #expect(zip(many, many.dropFirst()).allSatisfy { $1 - $0 >= LoopReaderProgress.tickGap })
        #expect(LoopReaderProgress.ticks([], width: width).isEmpty)
        #expect(LoopReaderProgress.ticks([0.5], width: 0).isEmpty)
    }

    @Test func aTickStandsWhereTheKnobStandsWhenItsChapterBegins() throws {
        let slider = LoopReaderProgress(value: 0, reversed: false, percent: "", position: "", onPreview: { _ in }, onSelected: { _ in })
        let tick = try #require(LoopReaderProgress.ticks([0.4], width: 200).first)
        #expect(abs(slider.target(tick, 200) - 0.4) < 0.0001)
    }
}
