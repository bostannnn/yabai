import CoreModel
import FeatureReaderCore
import Foundation
import Testing
@testable import FeatureReaderEPUB

@MainActor struct EpubScreensFixRoundOneAddedTests {
    @Test("Added fix round 1: recognized noteref uses supplied HTML without navigation or progress",
          arguments: ["chapter.xhtml", "notes.xhtml", nil] as [String?])
    func addedRecognizedNoterefUsesSuppliedContent(_ currentHref: String?) async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        let html = #"<p id="reference-a">Additional context about the quotation.</p>"#
        let link = EpubLink(href: "notes.xhtml#reference-a")
        h.book.footnoteHTML = html
        #expect(extractEpubNoteText(html, targetId: "reference-a") == nil)
        h.navigator.currentLocation = currentHref.map { epubScreenLocator(href: $0) }
        // The navigator can be ahead of the last accepted screen event.
        let original = h.navigator.currentLocation
        h.screen.openLink(link, noteContent: html)
        try await h.screen.linkTask?.value
        #expect(h.screen.footnote?.body == "Additional context about the quotation.")
        #expect(h.screen.footnote?.endnoteLink == (currentHref == "chapter.xhtml" ? link : nil))
        #expect(h.book.footnoteCalls == 0)
        #expect(h.navigator.currentLocation == original)
        #expect(h.navigator.moves.isEmpty)
        #expect(h.store.writes.withLock { $0.isEmpty })
    }

    @Test("Added fix round 1: ordinary anchors retain the extractor and navigation fallback")
    func addedOrdinaryAnchorsKeepExtractor() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        let link = EpubLink(href: "notes.xhtml#reference-a")
        h.book.footnoteHTML = #"<p id="reference-a">Additional context about the quotation.</p>"#
        h.screen.openLink(link); try await h.screen.linkTask?.value
        #expect(h.screen.footnote == nil)
        #expect(h.book.footnoteCalls == 1)
        #expect(h.navigator.moves.last?.0.href == link.href)
        h.book.footnoteHTML = #"<aside id="reference-a" class="footnote">A recognized anchor note.</aside>"#
        h.screen.openLink(link); try await h.screen.linkTask?.value
        #expect(h.screen.footnote?.body == "A recognized anchor note.")
        #expect(h.book.footnoteCalls == 2)
        #expect(h.navigator.moves.count == 1)
    }

    @Test("Added fix round 1: dispose and retry cancel screen-launched seeks, not the application scope",
          arguments: [false, true])
    func addedDisposeCancelsScreenLaunchedSeek(_ retry: Bool) async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.book.suspendProgression = true
        let seek = h.screen.perform { try await h.screen.seek(0.5) }
        try await epubEventually { h.book.gate != nil }
        if retry { h.screen.retry() } else { h.screen.dispose() }
        #expect(h.book.closed)
        #expect(seek.isCancelled)
        #expect(!h.screen.navigationPending)
        h.book.gate?.resume(); h.book.gate = nil
        _ = await seek.result
        #expect(h.navigator.moves.isEmpty)
        var applicationTaskRan = false
        try await h.scope.launch { @MainActor in
            try Task.checkCancellation(); applicationTaskRan = true
        }.value
        #expect(applicationTaskRan)
        if retry {
            h.screen.publication = h.book; h.screen.attach(h.navigator)
            h.book.suspendProgression = false
            try await h.screen.perform { try await h.screen.seek(0.7) }.value
            #expect(h.navigator.moves.count == 1)
        }
    }

    @Test("Added fix round 1: dispose invalidates a seek even when its caller owns the task")
    func addedDisposeInvalidatesDirectSeek() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.book.suspendProgression = true
        let seek = Task { try await h.screen.seek(0.5) }
        try await epubEventually { h.book.gate != nil }
        h.screen.dispose()
        h.book.gate?.resume(); h.book.gate = nil
        try await seek.value
        #expect(h.navigator.moves.isEmpty)
    }

    @Test("Added fix round 1: a cancelled link lookup cannot resume on a retried navigator")
    func addedRetryCancelsLinkLookup() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.book.suspendFootnote = true
        h.book.footnoteHTML = #"<p id="reference-a">Additional context about the quotation.</p>"#
        h.screen.openLink(.init(href: "notes.xhtml#reference-a"))
        let linkTask = try #require(h.screen.linkTask)
        try await epubEventually { h.book.footnoteGate != nil }
        h.screen.retry()
        #expect(linkTask.isCancelled)
        h.screen.publication = h.book; h.screen.attach(h.navigator)
        h.book.footnoteGate?.resume(); h.book.footnoteGate = nil
        _ = await linkTask.result
        #expect(!h.screen.readerTouched)
        #expect(h.navigator.moves.isEmpty)
        #expect(h.screen.footnote == nil)
    }

    @Test("Added fix round 1: curl deadline includes the final frame with early or late location",
          arguments: [false, true])
    func addedCurlDeadlineIncludesFinalFrame(_ locationAlreadyArrived: Bool) async throws {
        let scope = ReaderTaskScope(), frames = EpubManualClock(), deadline = EpubManualClock()
        defer { scope.cancel() }
        let driver = EpubFakeNavigator()
        let host = EpubPageCurlHost(scope: scope, clock: frames, sleep: { try await deadline.sleep($0) })
        host.navigator = driver; host.enabled = true
        host.bounds = .init(left: 0, top: 0, right: 393, bottom: 852)
        driver.onLocation = { event in host.onPageChanged(isAtBookStart: false, isAtBookEnd: event.isAtBookEnd) }
        driver.sendChanges = locationAlreadyArrived
        let turn = try #require(try await host.start(target: .Next, touchY: nil))
        try await epubEventually { await frames.pending > 0 }
        await frames.advance(16)
        try await epubEventually { turn.moved }
        if !locationAlreadyArrived {
            try await epubEventually { await deadline.pending > 0 }
            await deadline.advance(1990)
            host.onPageChanged(isAtBookStart: false, isAtBookEnd: false)
        }
        try await epubEventually { await frames.pending > 0 }
        // Let the separately scheduled timer register in the already-arrived branch too.
        for _ in 0..<100 { await Task.yield() }
        await deadline.advance(locationAlreadyArrived ? 2001 : 11)
        var ready: Bool?
        let awaiting = Task { ready = try await turn.awaitReady() }
        let end = ContinuousClock.now.advanced(by: .milliseconds(100))
        while ready == nil && ContinuousClock.now < end { await Task.yield() }
        #expect(ready == false)
        // Also release the frame on the unfixed implementation, so the red run cannot hang.
        await frames.advance(16)
        try await awaiting.value
        #expect(ready == false)
        #expect(turn.frames == nil)
        #expect(driver.snapshots == 1)
        driver.sendChanges = true
        let restore = Task { try await host.finish(turn, committed: false) }
        try await epubEventually { await frames.pending > 0 }
        await frames.advance(16)
        try await restore.value
        #expect(driver.currentLocation == turn.origin)
    }

    @Test("Added fix round 1: AUTO metadata taps use resolved RTL", arguments: [false, true])
    func addedAutoDirectionUsesEffectiveNavigatorRTL(_ strip: Bool) async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.book.model.metadata.readingProgression = .AUTO
        h.book.model.metadata.languages = ["ar"]
        h.navigator.effectiveReadingProgression = .RTL
        h.navigator.currentLocation = epubScreenLocator(5)
        h.screen.editPreferences { $0.pageTurnStyle = .Slide }
        if strip {
            try await EpubStripTapSurface(screen: h.screen).tap(at: .init(x: 1, y: 1), in: h.screen.window)
        } else { try await h.screen.tap(x: 1, width: 393) }
        #expect(h.navigator.currentLocation?.locations.position == 6)
        #expect(h.screen.curl.rightToLeft) // Curl and tap direction follow the same resolved progression.
    }

    @Test("Added fix round 1: remote document reports Fetching until it is obtained")
    func addedRemoteDocumentReportsFetching() async throws {
        let scope = ReaderTaskScope(), store = EpubScreenStore(), gate = EpubFixDocumentGate()
        defer { scope.cancel() }
        let item = ReadableItem(id: "remote", sourceType: .KAVITA, libraryId: "library", title: "Remote", format: .EPUB)
        let screen = EpubReaderScreenState(item: item, scope: scope, sessionStore: store,
            documentUriProvider: { _ in await gate.wait() }, opener: { _, _, _ in .Error(failure: .NotReadable) })
        let open = Task { try await screen.open() }
        try await epubEventually { await gate.waiting }
        #expect(screen.document == .Loading)
        #expect(screen.openingStatus == .Opening(.Fetching))
        await gate.release(); try await open.value
        #expect(screen.openingStatus == .Failed(.NotReadable))
        screen.dispose()
    }

    @Test("Added fix round 1: explicit end tap at a note saves finished progress and completes")
    func addedExplicitEndTapAtNoteFinishes() async throws {
        var completions = 0
        let h = try EpubScreenHarness(onCompletion: { completions += 1 }); defer { h.close() }
        try await h.screen.goToNote(.init(href: "notes.xhtml#n12"))
        try h.screen.acceptLocation(.init(locator: epubScreenLocator(10, href: "notes.xhtml"),
            page: .init(pageIndex: 9, totalPages: 10), isAtBookEnd: true))
        #expect(h.store.writes.withLock { $0.isEmpty })
        #expect(completions == 0)
        try await h.screen.tap(x: 392, width: 393)
        #expect(h.store.writes.withLock { $0.count } == 1)
        #expect(h.store.writes.withLock { $0.last?.isFinished } == true)
        #expect(h.store.writes.withLock { $0.last?.page } == 10)
        #expect(h.store.writes.withLock { $0.last?.syncState } == .DIRTY)
        #expect(completions == 1)
    }
}

private actor EpubFixDocumentGate {
    var continuation: CheckedContinuation<URL?, Never>?
    var waiting: Bool { continuation != nil }
    func wait() async -> URL? { await withCheckedContinuation { continuation = $0 } }
    func release() { continuation?.resume(returning: URL(fileURLWithPath: "/a/book.epub")); continuation = nil }
}
