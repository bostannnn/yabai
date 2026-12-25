import CoreModel
import FeatureReaderCore
import Foundation
import Testing
import YabaiUI
@testable import FeatureReaderEPUB

@MainActor struct EpubScreensAddedTests {
    @Test("Added: hydration failure has Kotlin NotReadable actions; cancellation stays cancellation")
    func addedHydrationFailure() async throws {
        let store = EpubScreenStore(), scope = ReaderTaskScope()
        defer { scope.cancel() }
        let screen = EpubReaderScreenState(item: epubScreenItem(), scope: scope, sessionStore: store,
            documentUri: URL(fileURLWithPath: "/a/book.epub"), opener: { _, _, _ in throw EpubTestTimeout() })
        try await screen.open()
        #expect(screen.openingStatus == .Failed(.NotReadable)); #expect(screen.publication == nil)
        guard case .Failed(let failure) = screen.openingStatus else { Issue.record("Expected the opening failure"); return }
        #expect(readerErrorActions(failure: failure, canRetry: true, canDownloadAgain: false) == [])
        let cancelled = EpubReaderScreenState(item: epubScreenItem(), scope: scope, sessionStore: store,
            documentUri: URL(fileURLWithPath: "/a/book.epub"), opener: { _, _, _ in throw CancellationError() })
        await #expect(throws: CancellationError.self) { try await cancelled.open() }
        #expect(cancelled.openingStatus != .Failed(.NotReadable))
    }
    @Test("Added: percentage seek waits for the service and a null answer does not navigate")
    func addedPercentageSeekAwaitsAnswer() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.book.suspendProgression = true
        let seek = Task { try await h.screen.seek(0.5) }
        try await epubEventually { h.book.gate != nil }
        #expect(h.book.requested == [0.5]); #expect(h.navigator.moves.isEmpty)
        h.book.gate?.resume(); h.book.gate = nil
        try await seek.value
        #expect(h.navigator.moves.last?.0 == h.book.progressionAnswer)
        #expect(h.navigator.moves.last?.1 == false)
        h.book.suspendProgression = false; h.book.progressionAnswer = nil
        try await h.screen.seek(0.75)
        #expect(h.navigator.moves.count == 1)
        #expect(h.screen.currentProgress == 0.75) // Kotlin leaves the dragged thumb here on null locate.
    }
    @Test("Added: restore progression fallback also hydrates its answer")
    func addedRestoreAwaitsProgression() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.restoredProgress = .init(itemId: h.screen.item.id, locatorType: .PERCENT, percent: 0.5)
        #expect(try await h.screen.restoredLocator(h.book) == h.book.progressionAnswer)
        #expect(h.book.requested == [0.5])
    }
    @Test("Added: mounted screen missing-file path keeps saved progress on background and close")
    func addedMissingFileOnScreen() async throws {
        let store = EpubScreenStore(), scope = ReaderTaskScope(), item = epubScreenItem()
        defer { scope.cancel() }
        let original = ReaderProgressSnapshot(itemId: item.id, locatorType: .CFI, page: 40,
            cfi: #"{"href":"chapter-3.xhtml","type":"application/xhtml+xml","locations":{"position":40}}"#,
            percent: 0.4, syncState: .CLEAN, updatedAtEpochMillis: 100)
        store.progressByItemIdFlow.set([item.id: original])
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let screen = EpubReaderScreenState(item: item, scope: scope, sessionStore: store,
            documentUri: directory.appendingPathComponent("nowhere/book.epub"), cachesDirectory: directory)
        screen.lifecycle.appear(); try await screen.open()
        #expect(screen.openingStatus == .Failed(.LocalFileGone))
        screen.lifecycle.background(); screen.lifecycle.close(); screen.dispose()
        #expect(store.writes.withLock { $0.isEmpty })
        #expect(store.progressByItemIdFlow.value[item.id] == original)
    }
    @Test("Added: iPhone Auto rotation, Compact strips and Island-safe insets")
    func addedPhoneLayout() throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        #expect(h.screen.preferences.layoutMode == .SinglePage)
        #expect(h.screen.contentInsets == .init(top: 79, bottom: 62))
        #expect(epubViewportSpacing(isLandscape: false, isCompact: true).containerInset == 40)
        h.screen.configure(window: .init(width: 852, height: 393), safeArea: .init(bottom: 21, leading: 59, trailing: 59), appBackgroundIsLight: true)
        #expect(h.screen.preferences.layoutMode == .SinglePage)
        #expect(h.screen.contentInsets == .init(top: 18, bottom: 49, leading: 59, trailing: 59))
        #expect(h.screen.sideStrip == 0)
        h.screen.pickPages(.Page)
        h.screen.configure(window: .init(width: 393, height: 852), safeArea: .init(), appBackgroundIsLight: true)
        h.screen.configure(window: .init(width: 852, height: 393), safeArea: .init(), appBackgroundIsLight: true)
        #expect(h.screen.preferences.layoutMode == .SinglePage)
        #expect(epubChapterPagesLeftLabel(6, short: true) == "6 left")
    }
    @Test("Added: panels are exclusive; hiding bars closes panels; Back leaves font page first")
    func addedPanels() throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.toggleContents(); h.screen.togglePreferences()
        #expect(h.screen.panels.isPreferencesOpen && !h.screen.panels.isContentsOpen)
        h.screen.panels.fontPickerOpen = true; h.screen.back()
        #expect(h.screen.panels.isPreferencesOpen && !h.screen.panels.fontPickerOpen)
        h.screen.back(); #expect(h.screen.panels.current == nil)
        h.screen.toggleContents(); h.screen.hideChrome()
        #expect(h.screen.panels.current == nil)
        h.screen.togglePreferences(); h.screen.toggleChrome()
        #expect(h.screen.panels.current == nil)
    }
    @Test("Added: footnote tap, Back and unconsumed swipe thresholds")
    func addedFootnoteCloseRules() throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.showFootnote(.init(body: "12. A note")); #expect(!h.screen.overlay.isVisible)
        h.screen.dismissFootnote(); #expect(h.screen.footnote == nil)
        h.screen.showFootnote(.init(body: "12. A note")); h.screen.back(); #expect(h.screen.footnote == nil)
        var drag = AppSheetDrag()
        drag.update(translation: 97, atTop: false)
        #expect(drag.offset == 0)
        drag.update(translation: 193, atTop: true)
        #expect(!drag.shouldDismiss(velocity: 1200))
        drag.update(translation: 194, atTop: true)
        #expect(drag.shouldDismiss(velocity: 0))
        drag.update(translation: 98, atTop: true)
        #expect(drag.shouldDismiss(velocity: 1201))
        drag.update(translation: 40, atTop: false)
        #expect(drag.offset == 0)
        #expect(!drag.shouldDismiss(velocity: 2000))
    }
    @Test("Added: note highlight timing, persistent pill, suppressed progress and original-page flush")
    func addedNoteReturn() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.touched(true)
        let original = h.screen.currentLocator
        try await h.screen.goToNote(.init(href: "notes.xhtml#n12"))
        #expect(h.screen.notes.arrived)
        #expect(h.store.writes.withLock { $0.isEmpty })
        #expect(h.screen.noteReturnLabel == "Back to page 1")
        try await epubEventually { await h.clock.pending > 0 }
        await h.clock.advance(299); #expect(!h.navigator.marked)
        await h.clock.advance(1); try await epubEventually { h.navigator.marked }
        try await epubEventually { await h.clock.pending > 0 }
        await h.clock.advance(1599); #expect(h.navigator.marked)
        await h.clock.advance(1); try await epubEventually { !h.navigator.marked }
        await h.clock.advance(8000)
        #expect(h.screen.noteReturnLabel == "Back to page 1")
        h.screen.showFootnote(.init(body: "Another note"))
        #expect(h.screen.noteReturnLabel == nil)
        h.screen.dismissFootnote()
        #expect(h.screen.noteReturnLabel == "Back to page 1")
        h.screen.lifecycle.appear(); h.screen.lifecycle.background()
        #expect(h.store.writes.withLock { $0.last?.page } == 1)
        #expect(h.store.writes.withLock { $0.last?.percent } == 0)
        try await h.screen.returnFromNote()
        #expect(h.navigator.currentLocation == original)
        #expect(h.screen.notes.jump == nil && h.screen.noteReturnLabel == nil)
    }
    @Test func noteReturnWaitsForArrivalAndEndsWhenLeavingTheFile() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.currentPage = 0
        h.navigator.sendChanges = false
        try await h.screen.goToNote(.init(href: "notes.xhtml#n12"))
        #expect(h.screen.noteReturnLabel == nil)
        h.screen.notes.locationChanged("notes.xhtml")
        #expect(h.screen.noteReturnLabel == "Back to where you were")
        #expect(!h.screen.showsPageFrame)
        h.screen.panels.toggle(.contents)
        #expect(h.screen.noteReturnLabel == nil)
        #expect(h.screen.showsPageFrame)
        h.screen.back()
        #expect(h.screen.noteReturnLabel == "Back to where you were")
        h.screen.translationShown = true
        #expect(h.screen.noteReturnLabel == nil)
        h.screen.translationShown = false
        h.screen.notes.locationChanged("chapter.xhtml")
        #expect(h.screen.noteReturnLabel == nil)
        #expect(h.screen.notes.jump == nil)
    }

    @Test func noteOpenedAmongNotesStillReturnsToTheText() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        let original = h.screen.currentLocator
        try await h.screen.goToNote(.init(href: "notes.xhtml#n12"))
        try await h.screen.goToNote(.init(href: "notes.xhtml#n13"))
        #expect(h.screen.noteReturnLabel == "Back to page 1")
        try await h.screen.returnFromNote()
        #expect(h.navigator.currentLocation == original)
    }

    @Test func noteReturnSourceFollowsTheText() {
        func place(_ href: String) -> EpubLocator { .init(href: href, mediaType: "application/xhtml+xml") }
        let first = EpubNoteReturn?.none.openingNote("notes.xhtml", from: place("one.xhtml"), page: 4, progress: 0.1)
        let second = Optional(first).openingNote("more.xhtml", from: place("notes.xhtml#n1"), page: 140, progress: 0.9)
        #expect(second.locator == first.locator && second.page == 4 && second.noteHref == "more.xhtml")
        // Notes at the end of their own chapter: a later note goes back to the page it was opened from.
        let own = EpubNoteReturn?.none.openingNote("one.xhtml", from: place("one.xhtml"), page: 4, progress: 0.1)
        #expect(Optional(own).openingNote("one.xhtml", from: place("one.xhtml"), page: 6, progress: 0.2).page == 6)
    }

    @Test func readerBackReturnsFromNote() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        let original = h.screen.currentLocator
        try await h.screen.goToNote(.init(href: "notes.xhtml#n12"))
        #expect(h.screen.notes.arrived)
        h.screen.back()
        try await epubEventually { h.navigator.currentLocation == original }
        #expect(h.screen.noteReturnLabel == nil)
    }

    @Test("Added: cancelled or timed-out curl restores the live location")
    func addedCurlTimeout() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.editPreferences { $0.pageTurnStyle = .Curl }
        h.navigator.sendChanges = false
        let turn = try #require(try await h.screen.curl.start(target: .Next, touchY: nil))
        try await h.frames { turn.moved }
        await h.clock.advance(2000)
        try await epubEventually { await h.clock.pending == 0 }
        #expect(try await turn.awaitReady() == false)
        h.navigator.sendChanges = true
        let restore = Task { try await h.screen.curl.finish(turn, committed: false) }
        try await h.frames { h.navigator.currentLocation == turn.origin }
        await h.clock.advance(16)
        try await restore.value
        #expect(h.navigator.currentLocation == turn.origin)
    }
    @Test("Added: rotation cancels a tap curl animation and restores its live page")
    func addedRotationCancelsTapCurl() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.editPreferences { $0.pageTurnStyle = .Curl }
        let original = h.navigator.currentLocation
        let tap = Task { try await h.screen.curl.tapTurner.turn(target: .Next) }
        try await h.frames { h.screen.curl.state.edge != nil }
        h.screen.configure(window: .init(width: 852, height: 393), safeArea: .init(), appBackgroundIsLight: true)
        try await h.frames { h.screen.curl.session == nil }
        await #expect(throws: CancellationError.self) { try await tap.value }
        #expect(h.navigator.currentLocation == original)
    }

}
