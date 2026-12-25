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
        func report(_ chapter: Int, _ index: Int) throws {
            let raw = locator(chapter, index)
            let range = (Double(index) / 3)...(Double(index + 1) / 3)
            if let event = EpubNavigatorLocation.measured(raw, range: range, width: 393, publication: book.model, blankColumn: false) {
                h.navigator.currentLocation = event.locator
                try h.navigator.pagination.receive(event)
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
        let first = locator(0, 0)
        #expect(EpubNavigatorLocation.measured(first, range: 0...0, width: 440, publication: book.model) == nil)
        let writes = h.store.writes.withLock { $0.count }
        try driver.pagination.receive(measure(first, 0, count: 3))
        #expect(reopened.openingStatus == .Opening(.FindingPage))
        try driver.pagination.receive(measure(locator(0, 2), 2, count: 3))
        reopened.leave()
        #expect(h.store.writes.withLock { $0.count } == writes)
        #expect(reopened.currentPage == 3 && reopened.framePage.pageIndex == 2)
        #expect(try reopened.currentLocator?.jsonString() == saved)
    }

    private func measure(_ raw: EpubLocator, _ index: Int, count: Int = 4) throws -> EpubNavigatorLocation {
        let span = 1 / Double(count)
        return try #require(EpubNavigatorLocation.measured(raw, range: (Double(index) * span)...(Double(index + 1) * span),
            width: 440, publication: publication().model, blankColumn: true))
    }

    private func quarter(_ chapter: Int, _ index: Int) -> EpubLocator {
        var value = locator(chapter, index)
        value.locations.progression = Double(index) / 4
        value.locations.totalProgression = (Double(chapter) + Double(index) / 4) / 3
        return value
    }

    private func reopening(_ saved: EpubLocator) throws -> EpubScreenHarness {
        let h = try EpubScreenHarness()
        h.book.model = publication().model
        h.screen.bookProgress = h.book.model.buildEpubBookProgress()
        h.screen.initialRestoreLocked = false
        let original = ReaderProgressSnapshot(itemId: h.screen.item.id, locatorType: .CFI,
            page: saved.locations.position, cfi: try saved.jsonString(), percent: saved.locations.totalProgression)
        h.store.progressByItemIdFlow.set([h.screen.item.id: original])
        try h.screen.restore()
        h.screen.initialLocator = h.screen.currentLocator
        h.screen.openingStatus = .Opening(.FindingPage)
        h.navigator.sendChanges = false
        h.screen.attach(h.navigator)
        return h
    }

    @Test(arguments: [1, 2])
    func oneScreenEarlyWithoutFurtherReportOpensWithoutSaving(_ index: Int) async throws {
        let saved = quarter(2, index)
        let h = try reopening(saved)
        defer { h.close() }
        let original = h.store.getProgress(item: h.screen.item)
        let shown = quarter(2, index - 1)
        try h.navigator.pagination.receive(measure(shown, index - 1))
        try await epubEventually { await h.clock.pending == 3 }
        await h.clock.advance(350)
        try await epubEventually { h.navigator.moves.count == 1 }
        #expect(h.navigator.moves.first?.0.locations.progression == (Double(index) + 0.5) / 4)
        #expect(h.navigator.moves.first?.1 == false)
        #expect(h.screen.openingStatus == .Opening(.FindingPage))
        await h.clock.advance(1_150)
        try await epubEventually { h.screen.openingStatus == .Open }
        #expect(h.screen.currentLocator == shown.withReadingOrderIndex(2))
        #expect(h.screen.framePage.pageIndex == index - 1)
        #expect(!h.screen.positionMovedSinceOpen && !h.completionRequested)
        h.screen.leave()
        #expect(h.store.writes.withLock { $0.isEmpty })
        #expect(h.store.getProgress(item: h.screen.item) == original)
        #expect(h.navigator.moves.count == 1)
    }

    @Test(arguments: [1, 3])
    func midpointRetryLandsAtSavedScreenWithoutFinishingBook(_ index: Int) async throws {
        let saved = quarter(2, index)
        let h = try reopening(saved)
        defer { h.close() }
        let original = h.store.getProgress(item: h.screen.item)
        let early = try measure(quarter(2, index - 1), index - 1)
        try h.navigator.pagination.receive(early)
        try await epubEventually { await h.clock.pending == 3 }
        await h.clock.advance(350)
        try await epubEventually { h.navigator.moves.count == 1 }
        #expect(h.navigator.moves.first?.0.locations.progression == (Double(index) + 0.5) / 4)
        try h.navigator.pagination.receive(early)
        try h.navigator.pagination.receive(measure(saved, index))
        await h.clock.advance(10_000)
        #expect(h.screen.openingStatus == .Open && h.screen.framePage.pageIndex == index)
        #expect(h.screen.curl.isAtBookEnd == (index == 3) && !h.completionRequested)
        h.screen.leave()
        #expect(h.navigator.moves.count == 1)
        #expect(h.store.getProgress(item: h.screen.item) == original)
        #expect(h.store.writes.withLock { $0.isEmpty })
    }

    @Test func lateCorrectionCannotFinishAnUntouchedBook() async throws {
        let saved = quarter(2, 3)
        let h = try reopening(saved)
        defer { h.close() }
        h.navigator.onJump = { [clock = h.clock] _ in try await clock.sleep(5_000); return true }
        try h.navigator.pagination.receive(measure(quarter(2, 2), 2))
        try await epubEventually { await h.clock.pending == 3 }
        await h.clock.advance(350)
        try await epubEventually { h.navigator.moves.count == 1 }
        await h.clock.advance(1_150)
        try await epubEventually { h.screen.openingStatus == .Open }
        #expect(h.screen.framePage.pageIndex == 2)
        try h.navigator.pagination.receive(measure(saved, 3))
        #expect(h.screen.curl.isAtBookEnd && !h.completionRequested)
        h.screen.leave()
        #expect(h.store.writes.withLock { $0.isEmpty })
    }

    @Test func blankColumnProbeCannotBlockOpening() async throws {
        let saved = quarter(2, 3)
        let h = try reopening(saved)
        defer { h.close() }
        let unprobed = try #require(EpubNavigatorLocation.measured(saved, range: 0.75...1, width: 440,
            publication: h.book.model))
        h.navigator.pagination.awaitingProbe(unprobed)
        try await epubEventually { await h.clock.pending == 2 }
        await h.clock.advance(1_500)
        try await epubEventually { h.screen.openingStatus == .Open }
        #expect(h.screen.currentLocator == saved.withReadingOrderIndex(2))
        try h.navigator.pagination.receive(measure(saved, 3))
        #expect(h.screen.framePage.isSecondColumnBlank)
        #expect(!h.completionRequested && h.store.writes.withLock { $0.isEmpty })
    }

    @Test func slowFirstMeasurementStillOpensTheSavedPage() async throws {
        let saved = quarter(2, 1)
        let h = try reopening(saved)
        defer { h.close() }
        try await epubEventually { await h.clock.pending == 1 }
        await h.clock.advance(15_000)
        try h.navigator.pagination.receive(measure(saved, 1))
        try await epubEventually { h.screen.openingStatus == .Open }
        await h.clock.advance(30_000)
        #expect(h.screen.openingStatus == .Open)
        #expect(h.screen.currentLocator == saved.withReadingOrderIndex(2))
        #expect(h.store.writes.withLock { $0.isEmpty })
    }

    @Test func noMeasuredReportOffersRetry() async throws {
        let h = try reopening(quarter(2, 1))
        defer { h.close() }
        try await epubEventually { await h.clock.pending == 1 }
        await h.clock.advance(30_000)
        try await epubEventually { h.screen.openingStatus == .Failed(.Unknown) }
        #expect(readerErrorActions(failure: .Unknown, canRetry: true, canDownloadAgain: false) == [.TryAgain])
        try h.navigator.pagination.receive(measure(quarter(2, 1), 1))
        #expect(!h.screen.initialRestoreLocked && h.store.writes.withLock { $0.isEmpty })
    }

    @Test(arguments: ["dispose", "layout", "jump"])
    func cancelsPendingCorrection(_ reason: String) async throws {
        let h = try reopening(quarter(2, 1))
        defer { h.close() }
        try h.navigator.pagination.receive(measure(quarter(2, 0), 0))
        try await epubEventually { await h.clock.pending == 3 }
        switch reason {
        case "dispose": h.screen.disposeNavigator()
        case "layout": h.screen.configure(window: .init(width: 852, height: 393), safeArea: .init(), appBackgroundIsLight: true)
        default:
            _ = try await h.navigator.go(to: quarter(0, 0), animated: false)
            try await epubEventually { await h.clock.waiting(for: 650) }
        }
        await h.clock.advance(2_000)
        try await epubEventually { await h.clock.pending <= 1 }
        #expect(h.navigator.moves.count == (reason == "jump" ? 1 : 0))
        #expect(!h.screen.initialRestoreLocked)
        #expect(h.store.writes.withLock { $0.isEmpty })
    }

    @Test func anchorAndQuoteTakePrecedenceOverProgression() throws {
        for quoted in [true, false] {
            var saved = quarter(1, 2)
            if quoted { saved.text.highlight = "watch" } else { saved.locations.fragments = ["watch"] }
            let h = try reopening(saved)
            defer { h.close() }
            try h.navigator.pagination.receive(measure(quarter(1, 0), 0))
            #expect(h.screen.openingStatus == .Open && h.screen.framePage.pageIndex == 0)
            #expect(h.navigator.moves.isEmpty)
        }
    }

    @Test func firstViewportAndExplicitJump() async throws {
        let h = try reopening(quarter(1, 0))
        defer { h.close() }
        let start = try measure(quarter(1, 0), 0)
        try h.navigator.pagination.receive(start)
        #expect(h.screen.framePage == EpubResourcePage(pageIndex: 0, totalPages: 4))
        h.screen.touched(true)
        try h.navigator.pagination.receive(start)
        #expect(h.store.writes.withLock { $0.isEmpty })
        _ = try await h.navigator.go(to: quarter(0, 0), animated: false)
        try h.navigator.pagination.receive(measure(quarter(0, 0), 0, count: 2))
        #expect(h.screen.currentPage == 1 && h.screen.framePage.totalPages == 2)
    }

    @Test(arguments: [false, true])
    func lostEdgeReconcilesLatestPairOnTimeoutOrLeave(_ leave: Bool) async throws {
        let h = try reopening(quarter(1, 3))
        defer { h.close() }
        try h.navigator.pagination.receive(measure(quarter(1, 3), 3))
        h.screen.touched(true)
        try h.navigator.pagination.receive(measure(quarter(2, 1), 1))
        try h.navigator.pagination.receive(measure(quarter(2, 2), 2))
        #expect(h.screen.currentPage == 8 && h.store.writes.withLock { $0.isEmpty })
        if !leave {
            try await epubEventually { await h.clock.waiting(for: 650) }
            await h.clock.advance(650)
            try await epubEventually { h.screen.currentPage == 11 }
        }
        h.screen.leave()
        let stored = try #require(h.store.getProgress(item: h.screen.item))
        #expect(stored.toReadiumLocator() == quarter(2, 2).withReadingOrderIndex(2))
        #expect(stored.page == 11 && stored.syncState == .DIRTY)
    }

    @Test func seekOneQuarterAndMissedBackwardEdgeExpireWithoutFurtherCallbacks() async throws {
        let h = try reopening(quarter(2, 0))
        defer { h.close() }
        try h.navigator.pagination.receive(measure(quarter(2, 0), 0))
        h.book.progressionAnswer = quarter(1, 1)
        try await h.screen.seek(0.25)
        #expect(h.navigator.moves.first?.0 == quarter(1, 1))
        try h.navigator.pagination.receive(measure(quarter(1, 0), 0))
        try await epubEventually { await h.clock.waiting(for: 650) }
        await h.clock.advance(650)
        try await epubEventually { h.screen.currentPage == 5 }
        try h.navigator.pagination.receive(measure(quarter(0, 0), 0))
        h.navigator.measurement = try measure(quarter(0, 2), 2)
        try await epubEventually { await h.clock.waiting(for: 650) }
        await h.clock.advance(650)
        try await epubEventually { h.screen.currentPage == 3 }
        #expect(h.store.getProgress(item: h.screen.item)?.toReadiumLocator() == quarter(0, 2).withReadingOrderIndex(0))
    }

    @Test(arguments: [false, true])
    func overlappingJumpOnlySupersedesOnSuccess(_ succeeds: Bool) async throws {
        let h = try reopening(quarter(1, 0))
        defer { h.close() }
        try h.navigator.pagination.receive(measure(quarter(1, 0), 0))
        let first = quarter(0, 0), second = quarter(2, 2)
        h.navigator.onJump = { [clock = h.clock] target in
            if target == first { try await clock.sleep(50); return true }
            return succeeds
        }
        let earlier = Task { try await h.navigator.go(to: first, animated: false) }
        try await epubEventually { await h.clock.waiting(for: 50) }
        let result = try await h.navigator.go(to: second, animated: false)
        #expect(result == succeeds)
        await h.clock.advance(50)
        _ = try await earlier.value
        try h.navigator.pagination.receive(measure(first, 0))
        if succeeds {
            #expect(h.screen.currentPage == 5)
            try h.navigator.pagination.receive(measure(second, 2))
        }
        #expect(h.screen.currentPage == (succeeds ? 11 : 1))
    }

    @Test func switchingToContinuousDiscardsTheUnsettledPageAndUsesTheVisibleChapterOnExit() throws {
        let h = try reopening(quarter(0, 3))
        defer { h.close() }
        try h.navigator.pagination.receive(measure(quarter(0, 3), 3))
        h.screen.touched(true)
        try h.navigator.pagination.receive(measure(quarter(1, 2), 2))
        #expect(h.screen.currentPage == 4)
        h.screen.pickPages(.Scroll)
        h.navigator.paginated = false
        try h.navigator.pagination.receive(measure(quarter(1, 1), 1), paginated: false)
        #expect(h.screen.currentPage == 6)
        h.navigator.visibleScrollLocation = try measure(quarter(2, 1), 1)
        h.screen.leave()
        let saved = try #require(h.store.getProgress(item: h.screen.item))
        #expect(saved.toReadiumLocator() == quarter(2, 1).withReadingOrderIndex(2))
        #expect(saved.page == 10 && !saved.isFinished)
    }

    @Test func unfinishedContinuousSeekDoesNotSaveTheOldViewportOrCompleteTheBook() async throws {
        let h = try reopening(quarter(0, 1))
        defer { h.close() }
        h.screen.pickPages(.Scroll)
        h.navigator.paginated = false
        try h.navigator.pagination.receive(measure(quarter(0, 1), 1), paginated: false)
        h.screen.touched(true)
        try h.navigator.pagination.receive(measure(quarter(0, 2), 2), paginated: false)
        let saved = try #require(h.store.getProgress(item: h.screen.item))
        #expect(saved.page == 3)
        h.navigator.visibleScrollLocation = try measure(quarter(2, 3), 3)
        h.navigator.scrollJumpPending = true
        let moved = try await h.navigator.go(to: quarter(1, 2), animated: false)
        #expect(moved)
        h.screen.leave()
        #expect(!h.completionRequested)
        #expect(h.store.getProgress(item: h.screen.item)?.cfi == saved.cfi)
        h.navigator.scrollJumpPending = false
        h.navigator.visibleScrollLocation = try measure(quarter(1, 2), 2)
        try h.navigator.pagination.receive(measure(quarter(1, 2), 2), paginated: false)
        h.screen.leave()
        #expect(h.store.getProgress(item: h.screen.item)?.page == 7)
    }

    @Test func partialFinalWindowDoesNotCompleteOrFlushFinished() throws {
        let h = try reopening(quarter(2, 2))
        defer { h.close() }
        try h.navigator.pagination.receive(measure(quarter(2, 2), 2))
        h.screen.touched(true)
        var last = quarter(2, 3)
        last.locations.progression = 0.88
        let partial = try #require(EpubNavigatorLocation.measured(last, range: 0.88...0.98, width: 440, publication: h.book.model))
        #expect(partial.page.pageIndex == 9 && partial.page.totalPages == 10)
        try h.navigator.pagination.receive(partial)
        h.screen.leave()
        #expect(!h.completionRequested && !h.screen.curl.isAtBookEnd)
        #expect(h.store.getProgress(item: h.screen.item)?.isFinished == false)
        last.locations.progression = 0.8999
        let end = try #require(EpubNavigatorLocation.measured(last, range: 0.8999...0.9999, width: 440, publication: h.book.model))
        try h.navigator.pagination.receive(end)
        #expect(!h.completionRequested && h.screen.curl.isAtBookEnd)
        #expect(h.store.getProgress(item: h.screen.item)?.isFinished == true)
    }

    @Test func curlWaitsForPreviousChapterEndBeforeSnapshot() async throws {
        let h = try EpubScreenHarness()
        defer { h.navigator.onTurn = nil; h.close() }
        h.screen.editPreferences { $0.pageTurnStyle = .Curl }
        let book = publication()
        h.screen.publication = book
        h.screen.bookProgress = book.model.buildEpubBookProgress()
        func report(_ raw: EpubLocator, _ range: ClosedRange<Double>) throws {
            if let event = EpubNavigatorLocation.measured(raw, range: range, width: 393, publication: book.model, blankColumn: false) {
                h.navigator.currentLocation = event.locator
                try h.navigator.pagination.receive(event)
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

    @Test func overlappingSlideTapsBothReachNavigator() async throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        var turns: [PageCurlTarget] = []
        h.navigator.onTurn = { [clock = h.clock] target in
            turns.append(target)
            if turns.count == 1 { try await clock.sleep(400); return true }
            return false
        }
        let turn = Task { try await h.screen.tap(x: 350, width: 393) }
        try await epubEventually { await h.clock.pending == 1 }
        await h.clock.advance(200)
        try await h.screen.tap(x: 350, width: 393)
        await h.clock.advance(200)
        try await turn.value
        #expect(turns == [.Next, .Next])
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
