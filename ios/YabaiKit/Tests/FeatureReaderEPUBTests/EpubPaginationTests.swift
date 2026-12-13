@testable import FeatureReaderCore
import Foundation
import Testing
@testable import FeatureReaderEPUB

@MainActor struct EpubPaginationTests {
    /// Four publication positions per chapter, three screens. The last screen
    /// spans two positions. A one-screen move need not add one to the label.
    private func locator(_ resource: Int, _ index: Int) -> EpubLocator {
        let start = Double(index) / 3
        return EpubLocator(href: "c\(resource).xhtml", mediaType: "application/xhtml+xml",
            locations: .init(progression: start, position: 1 + 4 * resource + index,
                totalProgression: (Double(resource) + start) / 3))
    }
    private func publication() -> EpubFakePublication {
        let book = EpubFakePublication()
        book.model = .init(readingOrder: (0..<3).map { EpubLink(href: "c\($0).xhtml") },
            positionsByReadingOrder: (0..<3).map { chapter in (0..<4).map { locator(chapter, $0) } })
        return book
    }

    @Test(arguments: [false, true])
    func tapOrSwipeAcrossChapterAndBackRestoresTheSameLocator(_ swipe: Bool) async throws {
        let h = try EpubScreenHarness()
        defer { h.navigator.onTurn = nil; h.close() }
        let book = publication()
        let screen = h.screen
        screen.publication = book
        screen.bookProgress = book.model.buildEpubBookProgress()
        var pagination = EpubPagination(initial: nil)
        func report(_ chapter: Int, _ index: Int) throws {
            let raw = locator(chapter, index)
            let range = (Double(index) / 3)...(Double(index + 1) / 3)
            if let event = pagination.receive(raw, range: range, publication: book.model, blankColumn: false) {
                h.navigator.currentLocation = event.locator
                try h.navigator.onLocation?(event)
            }
        }
        screen.touched(true)
        try report(0, 2)
        let saved = try #require(h.store.getProgress(item: screen.item)?.cfi)
        let chrome = EpubReaderChrome(screen: screen)
        #expect(chrome.slider.pageValue == "Page 3 of 12")
        h.navigator.onTurn = { target in
            if target == .Next {
                try report(1, 0)
            } else {
                let writes = h.store.writes.withLock { $0.count }
                try report(0, 0) // Preload before the pending .end scroll.
                #expect(h.store.writes.withLock { $0.count } == writes)
                #expect(chrome.slider.pageValue == "Page 5 of 12")
                try report(0, 2)
            }
            return true
        }
        if swipe { _ = try await h.navigator.goForward(animated: true) }
        else { try await screen.tap(x: 350, width: 393) }
        #expect(screen.framePage.pageIndex == 0 && chrome.slider.pageValue == "Page 5 of 12")
        if swipe { _ = try await h.navigator.goBackward(animated: true) }
        else { try await screen.tap(x: 44, width: 393) }
        #expect(screen.framePage.pageIndex == 2 && chrome.slider.pageValue == "Page 3 of 12")
        screen.leave()
        #expect(h.store.getProgress(item: screen.item)?.cfi == saved)

        let reopened = EpubReaderScreenState(item: screen.item, scope: h.scope, sessionStore: h.store,
            documentUri: URL(fileURLWithPath: "/book.epub"), opener: { _, _, _ in .Ready(publication: book) })
        defer { reopened.dispose() }
        try await reopened.open()
        let driver = EpubFakeNavigator()
        reopened.attach(driver)
        let initial = try #require(reopened.initialLocator)
        #expect(try initial.jsonString() == saved)
        var restore = EpubPagination(initial: initial)
        let first = locator(0, 0)
        #expect(restore.receive(first, range: 0...0, publication: book.model, blankColumn: false) == nil)
        #expect(restore.receive(first, range: 0...(1.0 / 3), publication: book.model, blankColumn: false) == nil)
        let event = restore.receive(locator(0, 2), range: (2.0 / 3)...1,
            publication: book.model, blankColumn: false)
        driver.output.yield(try #require(event))
        driver.output.finish()
        try await reopened.observeLocations(driver)
        #expect(reopened.currentPage == 3 && reopened.framePage.pageIndex == 2)
        #expect(try reopened.currentLocator?.jsonString() == saved)
    }

    @Test func firstViewportAndExplicitJump() throws {
        let model = publication().model
        var pages = EpubPagination(initial: nil)
        let start = locator(1, 0)
        #expect(pages.receive(start, range: 0...0, publication: model, blankColumn: false) == nil)
        let first = pages.receive(start, range: 0...0.25, publication: model, blankColumn: true)
        #expect(first?.page == EpubResourcePage(pageIndex: 0, totalPages: 4))
        #expect(pages.receive(start, range: 0...0.25, publication: model, blankColumn: true) == nil)
        pages.destination = locator(0, 0)
        #expect(pages.receive(locator(0, 0), range: 0...0.5, publication: model, blankColumn: false)?.page.pageIndex == 0)
    }

    @Test func curlWaitsForPreviousChapterEndBeforeSnapshot() async throws {
        let h = try EpubScreenHarness()
        defer { h.navigator.onTurn = nil; h.close() }
        h.screen.editPreferences { $0.pageTurnStyle = .Curl }
        let book = publication()
        h.screen.publication = book
        h.screen.bookProgress = book.model.buildEpubBookProgress()
        var pagination = EpubPagination(initial: nil)
        func report(_ raw: EpubLocator, _ range: ClosedRange<Double>) throws {
            if let event = pagination.receive(raw, range: range, publication: book.model, blankColumn: false) {
                h.navigator.currentLocation = event.locator
                try h.navigator.onLocation?(event)
            }
        }
        try report(locator(1, 0), 0...(1.0 / 3))
        h.navigator.onTurn = { target in
            #expect(target == .Previous)
            try report(locator(0, 0), 0...(1.0 / 3))
            return true
        }
        let turn = try #require(try await h.screen.curl.start(target: .Previous, touchY: nil))
        try await h.frames { turn.moved }
        await h.clock.advance(100)
        #expect(h.navigator.snapshots == 1 && turn.frames == nil)
        #expect(h.screen.currentPage == 5)
        try report(locator(0, 2), (2.0 / 3)...1)
        try await h.frames { turn.frames != nil }
        #expect(h.navigator.snapshots == 2 && h.screen.currentPage == 3)
        try await h.screen.curl.finish(turn, committed: true)
    }

    @Test func overlappingSlideTapIsDropped() async throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        var turns: [PageCurlTarget] = []
        h.navigator.onTurn = { [clock = h.clock] target in
            turns.append(target)
            if turns.count == 1 { try await clock.sleep(400) }
            return true
        }
        let turn = Task { try await h.screen.tap(x: 350, width: 393) }
        try await epubEventually { await h.clock.pending == 1 }
        await h.clock.advance(200)
        try await h.screen.tap(x: 350, width: 393)
        await h.clock.advance(200)
        try await turn.value
        #expect(turns == [.Next])
        h.navigator.onTurn = nil
        try await h.screen.tap(x: 350, width: 393)
        #expect(h.screen.currentPage == 2)
    }

    @Test func curlTapsQueueInOrder() async throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        h.screen.editPreferences { $0.pageTurnStyle = .Curl }
        let first = Task { try await h.screen.tap(x: 350, width: 393) }
        try await h.frames { h.screen.curl.state.edge != nil }
        let second = Task { try await h.screen.tap(x: 350, width: 393) }
        try await h.frames { h.navigator.moves.count == 2 && !h.screen.curl.tapTurner.isBusy }
        try await first.value
        try await second.value
        #expect(h.navigator.moves.map { $0.0.locations.position } == [2, 3])
        #expect(h.screen.currentPage == 3)
    }
}
