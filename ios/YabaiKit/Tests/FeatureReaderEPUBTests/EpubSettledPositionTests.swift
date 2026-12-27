import CoreModel
import FeatureReaderCore
import Foundation
import Testing
@testable import FeatureReaderEPUB

@MainActor struct EpubSettledPositionTests {
    @Test func offscreenFailureWaitsForItsChapter() throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.pickPages(.Scroll)
        var failures = EpubScrollFailures()
        failures.record(EpubTestTimeout(), at: 1, current: 0, screen: h.screen)
        #expect(h.screen.openingStatus == .Open)
        #expect(h.screen.lastError == nil)
        let layout = try #require(EpubContinuousLayout(heights: failures.heights([0: 1200], viewport: 600),
            anchor: 0, origin: 0, viewport: 600, count: 2))
        let readable = try #require(layout.location(at: 950, in: h.book.model))
        #expect(!readable.isAtBookEnd)
        let early = failures.showIfNeeded(at: 0, screen: h.screen)
        #expect(!early)
        let next = try #require(layout.index(at: layout.clamp(1200)))
        #expect(next == 1)
        let reached = failures.showIfNeeded(at: next, screen: h.screen)
        #expect(reached)
        #expect(h.screen.openingStatus == .Failed(.NotReadable))
        #expect(h.screen.lastError != nil)
        #expect(h.store.writes.withLock { $0.isEmpty })
    }

    @Test func currentChapterFailureIsImmediate() throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.pickPages(.Scroll)
        var failures = EpubScrollFailures()
        failures.record(EpubTestTimeout(), at: 0, current: 0, screen: h.screen)
        #expect(h.screen.openingStatus == .Failed(.NotReadable))
        h.screen.leave()
        #expect(h.store.writes.withLock { $0.isEmpty })
    }

    private func drag(_ h: EpubScreenHarness, from page: Int, target: PageCurlTarget = .Next) async throws -> EpubPageCurlSession {
        h.screen.editPreferences { $0.pageTurnStyle = .Curl }
        let nav = h.navigator
        nav.onLocation = { [weak nav] event in
            try nav?.pagination.receive(.init(locator: event.locator, page: event.page,
                isAtBookEnd: event.page.pageIndex == 9))
        }
        _ = try await nav.jump(to: epubScreenLocator(page), animated: false)
        h.screen.touched(true)
        let turn = try #require(try await h.screen.curl.start(target: target, touchY: 780))
        try await h.frames { turn.frames != nil }
        return turn
    }

    @Test func cancelledCurlDoesNotSavePreviewOrSnapBack() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        let turn = try await drag(h, from: 3)
        #expect(h.screen.currentPage == 3)
        #expect(h.store.writes.withLock { $0.isEmpty })
        var ended = false
        let finish = Task {
            defer { ended = true }
            try await h.screen.curl.finish(turn, committed: false)
        }
        try await h.frames { ended }
        try await finish.value
        #expect(h.navigator.currentLocation == turn.origin)
        h.screen.leave()
        #expect(h.screen.currentPage == 3)
        #expect(h.store.writes.withLock { $0.isEmpty })
    }

    @Test func leavingDuringCurlToLastPageDoesNotFinish() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.touched(true)
        _ = try await drag(h, from: 9)
        h.navigator.measurement = h.navigator.pagination.visible
        h.screen.leave()
        h.screen.dispose()
        #expect(!h.screen.canFinishBook)
        #expect(h.store.writes.withLock { $0.count } == 1)
        #expect(h.store.writes.withLock { $0.allSatisfy { $0.page == 9 && !$0.isFinished } })
        #expect(h.store.getProgress(item: h.screen.item)?.page == 9)
    }

    @Test(arguments: ["back", "background", "dispose"])
    func tapSavesTargetBeforeAnimationEnds(_ exit: String) async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.lifecycle.appear()
        h.screen.editPreferences { $0.pageTurnStyle = .Curl }
        let tap = h.screen.perform { try await h.screen.tap(x: 380, width: 393) }
        try await h.frames { h.screen.curl.state.edge != nil }
        if exit == "background" {
            h.screen.lifecycle.background()
        } else {
            if exit == "back" { h.screen.back() }
            h.screen.dispose()
        }
        #expect(h.store.getProgress(item: h.screen.item)?.page == 2)
        #expect(h.screen.curl.session == nil)
        try await h.frames { !h.screen.curl.tapTurner.isBusy }
        _ = await tap.result
        #expect(h.store.getProgress(item: h.screen.item)?.toReadiumLocator()?.locations.position == 2)
    }

    private func finger(_ x: Float, _ time: Int64, pressed: Bool = true) -> ReaderPointerSample {
        .init(id: 1, position: .init(x: x, y: 426), pressed: pressed, timeMillis: time)
    }

    @Test(arguments: [true, false])
    func releasedDragSavesTargetOnImmediateLeave(_ earlyRelease: Bool) async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.editPreferences { $0.pageTurnStyle = .Curl }
        h.screen.touched(true)
        let curl = h.screen.curl
        _ = curl.receive([finger(354, 0)])
        _ = curl.receive([finger(80, 100)])
        if !earlyRelease { try await h.frames { curl.session?.frames != nil } }
        _ = curl.receive([finger(40, 120, pressed: false)])
        if earlyRelease { try await h.frames { curl.session?.frames != nil } }
        h.screen.leave()
        h.screen.dispose()
        #expect(h.store.getProgress(item: h.screen.item)?.page == 2)
        try await h.frames { !curl.tapTurner.isBusy }
        #expect(h.store.getProgress(item: h.screen.item)?.page == 2)
    }

    @Test func forwardFlickDuringBackwardCurlCannotFinish() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        let turn = try await drag(h, from: 10, target: .Previous)
        #expect(!h.screen.canFinishBook)
        h.screen.touched([finger(350, 0)])
        h.screen.touched([finger(200, 40)])
        h.screen.touched([finger(50, 80, pressed: false)])
        try await h.screen.tap(x: 380, width: 393)
        #expect(!h.completionRequested)
        try await h.screen.curl.finish(turn, committed: true)
        #expect(h.store.getProgress(item: h.screen.item)?.page == 9)
        #expect(h.store.getProgress(item: h.screen.item)?.isFinished == false)
    }

    @Test func refusedSnapBackDoesNotPublishThePreview() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        let turn = try await drag(h, from: 9)
        h.navigator.onJump = { _ in false }
        try await h.screen.curl.finish(turn, committed: false)
        h.screen.leave()
        #expect(h.screen.currentPage == 9 && !h.screen.canFinishBook)
        #expect(h.store.writes.withLock { $0.isEmpty })
    }

    @Test(arguments: [9, 8, 3])
    func snapBackUsesLatestLayout(_ origin: Int) async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        let samePage = origin >= 8
        let turn = try await drag(h, from: origin)
        h.screen.configure(window: .init(width: 852, height: 393), safeArea: .init(), appBackgroundIsLight: true)
        let finish = Task { try await h.screen.curl.finish(turn, committed: false) }
        try await epubEventually { h.navigator.currentLocation == turn.origin }
        let latest = EpubNavigatorLocation(locator: epubScreenLocator(samePage ? 8 : 5),
            page: .init(pageIndex: samePage ? 2 : 1, totalPages: 3), isAtBookEnd: samePage)
        try h.navigator.pagination.receive(latest)
        try await h.frames { h.screen.curl.session == nil }
        try await finish.value
        try h.navigator.pagination.receive(latest)
        #expect(h.screen.framePage == latest.page)
        #expect(h.screen.canFinishBook == samePage)
        h.screen.leave()
        if samePage { #expect(h.store.writes.withLock { $0.isEmpty }) }
        else { #expect(h.store.getProgress(item: h.screen.item)?.page == 5) }
    }

    @Test func retryUsesLatestSavedPlaceWithoutRewritingIt() async throws {
        let item = epubScreenItem(), store = EpubScreenStore(), scope = ReaderTaskScope()
        let screen = EpubReaderScreenState(item: item, scope: scope, sessionStore: store,
            documentUri: URL(fileURLWithPath: "/book.epub"), opener: { _, _, _ in .Ready(publication: EpubFakePublication()) })
        defer { screen.dispose(); scope.cancel() }
        store.progressByItemIdFlow.set([item.id: .init(itemId: item.id, locatorType: .CFI, page: 2,
            cfi: try epubScreenLocator(2).jsonString())])
        try await screen.open()
        func show(_ locator: EpubLocator) throws {
            try screen.acceptLocation(.init(locator: locator, page: .init(pageIndex: (locator.locations.position ?? 1) - 1,
                totalPages: 10), isAtBookEnd: false))
        }
        try show(#require(screen.initialLocator))
        screen.touched(true)
        try show(epubScreenLocator(7))
        let latest = try #require(store.getProgress(item: item))
        #expect(latest.page == 7)
        screen.openingStatus = .Failed(.NotReadable)
        screen.retry()
        try await screen.open()
        #expect(screen.initialLocator == latest.toReadiumLocator())
        try show(#require(screen.initialLocator))
        screen.leave()
        #expect(store.getProgress(item: item) == latest)
        #expect(store.writes.withLock { $0.count } == 1)
    }
}
