import CoreModel
import FeatureReaderCore
import Testing
@testable import FeatureReaderEPUB

@MainActor struct EpubCompletionPersistenceTests {
    @Test func finishRequiresVisibleEnd() throws {
        var completions = 0
        let h = try EpubScreenHarness(onCompletion: { completions += 1 })
        defer { h.close() }
        try h.screen.acceptLocation(.init(locator: epubScreenLocator(5),
            page: .init(pageIndex: 4, totalPages: 8), isAtBookEnd: false))
        #expect(!h.screen.canFinishBook)
        h.screen.finishBook()
        #expect(!h.completionRequested)
        #expect(completions == 0)
        #expect(h.store.getProgress(item: h.screen.item)?.isFinished != true)
    }

    @Test func lastPositionBeforeBottom() throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        h.screen.pickPages(.Scroll)
        h.screen.touched(true)
        try h.screen.acceptLocation(.init(locator: epubScreenLocator(10, href: "notes.xhtml"),
            page: .init(pageIndex: 0, totalPages: 1), isAtBookEnd: false))
        let before = try #require(h.store.getProgress(item: h.screen.item))
        #expect(!before.isFinished)
        h.screen.leave()
        let after = try #require(h.store.getProgress(item: h.screen.item))
        #expect(!after.isFinished)
        #expect(after.page == 10)
        #expect(after.percent == 0.9)
        #expect(after.toReadiumLocator() == h.screen.currentLocator)
    }

    @Test func finalScreenStartsBeforeLastPositionAndMovingBackResetsCompletion() throws {
        var completions = 0
        let h = try EpubScreenHarness(onCompletion: { completions += 1 })
        defer { h.close() }
        h.book.model.positionsByReadingOrder = [(1...8).map { epubScreenLocator($0) },
            [9, 10].map { epubScreenLocator($0, href: "notes.xhtml") }]
        h.screen.bookProgress = h.book.model.buildEpubBookProgress()
        h.screen.touched(true)
        let last = EpubNavigatorLocation(locator: epubScreenLocator(9, href: "notes.xhtml"),
            page: .init(pageIndex: 0, totalPages: 1), isAtBookEnd: true)
        try h.screen.acceptLocation(last)
        try h.screen.acceptLocation(last)
        #expect(h.screen.canFinishBook)
        h.screen.leave()
        let end = try #require(h.store.getProgress(item: h.screen.item))
        #expect(completions == 0)
        #expect(end.isFinished)
        #expect(end.page == 10)
        #expect(end.percent == 1)
        #expect(end.toReadiumLocator() == h.screen.currentLocator)
        #expect(end.toReadiumLocator()?.locations.position == 9)

        try h.screen.acceptLocation(.init(locator: epubScreenLocator(8),
            page: .init(pageIndex: 7, totalPages: 8), isAtBookEnd: false))
        h.screen.leave()
        let previous = try #require(h.store.getProgress(item: h.screen.item))
        #expect(!previous.isFinished)
        #expect(previous.page == 8)
        #expect(previous.percent == 0.7)
    }

    @Test func endnoteVisitKeepsOriginUntilExplicitFinish() async throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        let origin = h.screen.currentLocator
        try await h.screen.goToNote(.init(href: "notes.xhtml#n12"))
        try h.screen.acceptLocation(.init(locator: epubScreenLocator(10, href: "notes.xhtml"),
            page: .init(pageIndex: 0, totalPages: 1), isAtBookEnd: true))
        h.screen.leave()
        let visit = try #require(h.store.getProgress(item: h.screen.item))
        #expect(!visit.isFinished)
        #expect(visit.toReadiumLocator() == origin)
        try await h.screen.tap(x: 392, width: 393)
        h.screen.leave()
        let finished = try #require(h.store.getProgress(item: h.screen.item))
        #expect(finished.isFinished)
        #expect(finished.percent == 1)
        #expect(finished.toReadiumLocator() == h.screen.currentLocator)
    }

    @Test(arguments: [false, true])
    func restoringAloneDoesNotRewriteCompletion(_ finished: Bool) throws {
        let scope = ReaderTaskScope(), store = EpubScreenStore(), item = epubScreenItem()
        var completions = 0
        let screen = EpubReaderScreenState(item: item, scope: scope, sessionStore: store,
            onCompletionRequested: { completions += 1 })
        defer { screen.dispose(); scope.cancel() }
        let locator = epubScreenLocator(10, href: "notes.xhtml")
        let original = ReaderProgressSnapshot(itemId: item.id, locatorType: .CFI, page: 10,
            cfi: try locator.jsonString(), percent: finished ? 1 : 0.9, isFinished: finished)
        store.progressByItemIdFlow.set([item.id: original])
        try screen.restore()
        screen.publication = EpubFakePublication()
        let restored = EpubNavigatorLocation(locator: locator, page: .init(pageIndex: 0, totalPages: 1),
            isAtBookEnd: !finished)
        try screen.acceptLocation(restored)
        try screen.acceptLocation(restored)
        screen.leave()
        #expect(completions == 0)
        #expect(store.writes.withLock { $0.isEmpty })
        #expect(store.getProgress(item: item) == original)
    }

    @Test(arguments: [false, true])
    func navigationToEndWithoutTouchOrThroughContents(_ throughContents: Bool) async throws {
        var completions = 0
        let h = try EpubScreenHarness(onCompletion: { completions += 1 })
        defer { h.close() }
        if throughContents { try await h.screen.navigate(.init(href: "notes.xhtml")) }
        try h.screen.acceptLocation(.init(locator: epubScreenLocator(10, href: "notes.xhtml"),
            page: .init(pageIndex: 0, totalPages: 1), isAtBookEnd: true))
        h.screen.leave()
        #expect(completions == 0)
        #expect(h.store.getProgress(item: h.screen.item)?.isFinished == true)
    }

    @Test func theLastPageStaysOpenUntilTheNextTurn() async throws {
        var completions = 0
        let h = try EpubScreenHarness(onCompletion: { completions += 1 })
        defer { h.close() }
        try await h.screen.tap(x: 392, width: 393)
        try h.screen.acceptLocation(.init(locator: epubScreenLocator(10, href: "notes.xhtml"),
            page: .init(pageIndex: 0, totalPages: 1), isAtBookEnd: true))
        #expect(completions == 0)
        try await h.screen.tap(x: 392, width: 393)
        #expect(completions == 1)
        // Finished was closed again: the page is still there, and so is the turn after it.
        try await h.screen.tap(x: 392, width: 393)
        #expect(completions == 2)
    }

    @Test func pendingSeekKeepsLastConfirmedLocation() async throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        h.screen.touched(true)
        try h.screen.acceptLocation(.init(locator: epubScreenLocator(10, href: "notes.xhtml"),
            page: .init(pageIndex: 0, totalPages: 1), isAtBookEnd: false))
        let before = try #require(h.store.getProgress(item: h.screen.item))
        h.book.suspendProgression = true
        let seek = Task { try await h.screen.seek(0.5) }
        try await epubEventually { h.book.gate != nil }
        h.screen.leave()
        #expect(h.store.getProgress(item: h.screen.item) == before)
        h.book.gate?.resume()
        try await seek.value
    }
}
