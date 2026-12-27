import CoreModel
import FeatureReaderCore
import Synchronization
import Testing
@testable import FeatureReaderEPUB

@MainActor struct EpubCompletionPersistenceTests {
    @Test func finishThenTurnBackTimesOneVisitUntilLeave() async throws {
        let recorder = EpubTimeRecorder()
        let h = try EpubScreenHarness(recorder: recorder)
        defer { h.close() }
        h.screen.start()
        try h.screen.acceptLocation(.init(locator: epubScreenLocator(10),
            page: .init(pageIndex: 9, totalPages: 10), isAtBookEnd: true))
        try await Task.sleep(for: .milliseconds(5))
        h.screen.finishBook()
        #expect(h.completionRequested)
        try h.screen.acceptLocation(.init(locator: epubScreenLocator(8),
            page: .init(pageIndex: 7, totalPages: 10), isAtBookEnd: false))
        try await Task.sleep(for: .milliseconds(5))
        #expect(recorder.records.isEmpty)
        h.screen.leave()
        try await h.frames { recorder.records.count == 1 }
        let record = try #require(recorder.records.first)
        #expect(record.fromPage == 1 && record.toPage == 8)
        #expect(record.endedAtEpochMillis - record.startedAtEpochMillis >= 10)
    }

    @Test func refusedNoteEntryDoesNotFreezeProgress() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.navigator.onJump = { _ in false }
        try await h.screen.goToNote(.init(href: "notes.xhtml#n12"))
        #expect(h.screen.notes.jump == nil)
        try h.screen.acceptLocation(.init(locator: epubScreenLocator(4),
            page: .init(pageIndex: 3, totalPages: 9), isAtBookEnd: false))
        h.screen.leave()
        #expect(h.store.getProgress(item: h.screen.item)?.page == 4)
    }

    @Test func refusedOrUnconfirmedReturnKeepsOriginAndCanRetry() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        let origin = h.screen.currentLocator
        try await h.screen.goToNote(.init(href: "notes.xhtml#n12"))
        h.navigator.onJump = { _ in false }
        try await h.screen.goToNote(.init(href: "other-notes.xhtml#n13"))
        #expect(h.screen.notes.jump?.noteHref == "notes.xhtml")
        for accepted in [false, true] {
            h.navigator.onJump = { _ in accepted }
            try await h.screen.returnFromNote()
            #expect(h.screen.noteReturnLabel == "Back to page 1")
            h.screen.leave()
            #expect(h.store.getProgress(item: h.screen.item)?.toReadiumLocator() == origin)
        }
        try h.screen.acceptLocation(.init(locator: epubScreenLocator(),
            page: .init(pageIndex: 0, totalPages: 9), isAtBookEnd: false))
        #expect(h.screen.notes.jump == nil)
    }

    @Test func blockedScrollAtShortEndnoteKeepsFocus() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.pickPages(.Scroll)
        let layout = try #require(EpubContinuousLayout(heights: [0: 2000, 1: 200], anchor: 0,
            origin: 0, viewport: 700, count: 2))
        let y = layout.clamp(2000)
        try await h.screen.goToNote(.init(href: "notes.xhtml#n12"))
        let focused = layout.focusAfterDrag(1, from: y, to: y + 100)
        let event = try #require(layout.location(at: y, in: h.book.model, focused: focused))
        #expect(event.isAtBookEnd)
        try h.screen.acceptLocation(event)
        #expect(h.screen.noteReturnLabel == "Back to page 1")
        #expect(h.store.writes.withLock { $0.isEmpty })
        #expect(layout.focusAfterDrag(1, from: y, to: y - 100) == nil)
    }

    @Test func lastFixedPairFinishesAndReopensAtLeadingLocator() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.book.model.metadata.layout = .FIXED
        let pages = ["cover.xhtml", "left.xhtml", "right.xhtml"]
        h.book.model.readingOrder = pages.map { .init(href: $0) }
        h.book.model.positionsByReadingOrder = pages.enumerated().map { [epubScreenLocator($0.offset + 1, href: $0.element)] }
        h.screen.bookProgress = h.book.model.buildEpubBookProgress()
        let left = epubScreenLocator(2, href: "left.xhtml")
        #expect(h.book.model.fixedSpread(left, visibleHrefs: ["left.xhtml"])?.isAtBookEnd == false)
        let pair = try #require(h.book.model.fixedSpread(left, visibleHrefs: ["left.xhtml", "right.xhtml"]))
        h.screen.touched(true)
        try h.screen.acceptLocation(pair)
        #expect(h.screen.canFinishBook)
        try await h.screen.tap(x: 392, width: 393)
        #expect(h.completionRequested)
        h.screen.leave()
        let saved = try #require(h.store.getProgress(item: h.screen.item))
        #expect(saved.isFinished && saved.toReadiumLocator()?.locations.position == 2)
    }

    @Test func slideCountsBothColumnsUntilTheBlankLastSpread() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.editPreferences { $0.layoutMode = .DoublePage; $0.pageTurnStyle = .Slide }
        #expect(!h.screen.curl.enabled)
        h.navigator.columnCount = "2"
        var page = EpubResourcePage(pageIndex: 0, totalPages: 3)
        page.isSecondColumnBlank = try await h.screen.curl.secondColumnBlank(page)
        try h.screen.acceptLocation(.init(locator: epubScreenLocator(), page: page, isAtBookEnd: false))
        #expect(epubFolioLabel(1, total: 10, second: h.screen.secondSpreadPage) == "1–3 / 10\u{2003} · \u{2003}7 left")
        page.pageIndex = 2
        #expect(try await h.screen.curl.secondColumnBlank(page))
        h.navigator.columnCount = "1"
        page.pageIndex = 0
        #expect(try await h.screen.curl.secondColumnBlank(page))
    }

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

    @Test func endnoteVisitKeepsOriginThroughExplicitFinish() async throws {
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
        let saved = try #require(h.store.getProgress(item: h.screen.item))
        #expect(!saved.isFinished && saved.toReadiumLocator() == origin)
        #expect(!h.completionRequested && h.screen.noteReturnLabel == "Back to page 1")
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

private final class EpubTimeRecorder: JournalReadingSessionRecorder {
    private let storage = Mutex<[JournalReadingSessionInput]>([])
    var records: [JournalReadingSessionInput] { storage.withLock { $0 } }
    func recordReadingSession(input: JournalReadingSessionInput) async throws {
        storage.withLock { $0.append(input) }
    }
}
