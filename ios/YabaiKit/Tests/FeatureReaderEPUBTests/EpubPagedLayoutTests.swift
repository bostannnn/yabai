import FeatureReaderCore
import Testing
@testable import FeatureReaderEPUB

@MainActor struct EpubPagedLayoutTests {
    @Test func automaticSpreadNeedsATabletAndExplicitChoicesSurviveRotation() throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        func rotate(_ width: Int, _ height: Int) -> EpubReaderLayoutMode {
            h.screen.configure(window: .init(width: width, height: height), safeArea: .init(), appBackgroundIsLight: true)
            return h.screen.preferences.layoutMode
        }
        #expect(rotate(874, 402) == .SinglePage)
        #expect(rotate(1180, 820) == .DoublePage)
        #expect(rotate(820, 1180) == .SinglePage)
        h.screen.pickPages(.Spread)
        #expect(rotate(402, 874) == .DoublePage)
        h.screen.pickPages(.Auto)
        #expect(h.screen.preferences.layoutMode == .SinglePage)
        h.screen.pickPages(.Scroll)
        #expect(rotate(1180, 820) == .Scroll)
        #expect(h.screen.continuousReading)
    }

    @Test func folioReservesSpaceEvenWithoutAHomeIndicator() throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        h.screen.configure(window: .init(width: 375, height: 667), safeArea: .init(), appBackgroundIsLight: false)
        #expect(h.screen.contentInsets.bottom == 44)
        h.screen.pickPages(.Scroll)
        #expect(h.screen.contentInsets.bottom == 0)
    }

    @Test func consecutiveReflowsKeepTheUnroundedPassageUntilNavigation() async throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        let pages = h.navigator.pagination
        let passage = epubScreenLocator(4)
        h.navigator.currentLocation = passage
        h.screen.pickPages(.Spread)
        // The wider spread starts considerably earlier than the original page.
        h.navigator.currentLocation = epubScreenLocator(1)
        try pages.receive(.init(locator: epubScreenLocator(1),
                                page: .init(pageIndex: 0, totalPages: 2), isAtBookEnd: false))
        h.screen.pickPages(.Scroll)
        try pages.receive(.init(locator: epubScreenLocator(3),
                                page: .init(pageIndex: 0, totalPages: nil), isAtBookEnd: false), paginated: false)
        h.screen.pickPages(.Page)
        #expect(pages.passage == passage)
        try pages.receive(.init(locator: passage, page: .init(pageIndex: 3, totalPages: 10), isAtBookEnd: false))
        _ = try await h.navigator.goForward(animated: false)
        #expect(pages.passage == nil)
    }

    @Test func nativeSwipeAfterReflowReplacesTheRetainedPassage() throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        let pages = h.navigator.pagination
        h.navigator.currentLocation = epubScreenLocator(4)
        h.screen.pickPages(.Spread)
        try pages.receive(.init(locator: epubScreenLocator(1),
                                page: .init(pageIndex: 0, totalPages: 2), isAtBookEnd: false))
        #expect(pages.passage == epubScreenLocator(4))
        // Native swipes report a viewport without calling navigate(to:).
        h.navigator.currentLocation = epubScreenLocator(6)
        try pages.receive(.init(locator: epubScreenLocator(6),
                                page: .init(pageIndex: 1, totalPages: 2), isAtBookEnd: false))
        #expect(pages.passage == nil)
        h.screen.pickPages(.Scroll)
        #expect(pages.passage == epubScreenLocator(6))
    }

    @Test func turnStyleKeepsPaginationAndReducedMotionUsesInstantRtlTurns() async throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        let generation = h.navigator.pagination.layoutGeneration
        h.navigator.effectiveReadingProgression = .RTL
        h.screen.editPreferences { $0.pageTurnStyle = .Curl }
        #expect(h.navigator.pagination.layoutGeneration == generation)
        #expect(h.screen.curl.enabled && h.screen.curl.rightToLeft)
        h.screen.reduceMotion = true
        h.screen.updateCurl()
        #expect(!h.screen.curl.enabled)
        try await h.screen.tap(x: 0, width: 402)
        try await h.screen.tap(x: 402, width: 402)
        #expect(h.navigator.moves.map { $0.0.locations.position } == [2, 1])
        #expect(h.navigator.moves.allSatisfy { !$0.1 })
    }

    @Test func scrollToSpreadCorrectsAStaleFirstViewportWithoutChangingChapter() async throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        h.screen.pickPages(.Scroll)
        h.navigator.pagination.movedFromPassage() // A drag in Scroll takes precedence over the incoming page.
        h.navigator.currentLocation = epubScreenLocator(6)
        h.screen.pickPages(.Spread)
        try h.navigator.pagination.receive(.init(locator: epubScreenLocator(1),
            page: .init(pageIndex: 0, totalPages: 5), isAtBookEnd: false))
        try await epubEventually { await h.clock.waiting(for: 350) }
        await h.clock.advance(350)
        try await epubEventually { !h.navigator.moves.isEmpty }
        let correction = try #require(h.navigator.moves.first)
        #expect(correction.0.href == "chapter.xhtml")
        #expect(correction.0.locations.progression == 0.5)
        #expect(!correction.1)
    }
}
