import CoreModel
import FeatureReaderCore
import Foundation
import Testing
@testable import FeatureReaderEPUB

struct EpubContinuousLayoutTests {
    private func book(_ direction: EpubReadingProgression = .LTR) -> EpubPublicationModel {
        let links = ["a.xhtml", "title.xhtml", "b.xhtml"].map { EpubLink(href: $0) }
        let groups: [[EpubLocator]] = [
            (1...4).map { epubScreenLocator($0, href: links[0].href) },
            [epubScreenLocator(5, href: links[1].href)],
            (6...10).map { epubScreenLocator($0, href: links[2].href) }
        ]
        return EpubPublicationModel(readingOrder: links, positionsByReadingOrder: groups,
                                    metadata: .init(readingProgression: direction))
    }

    @Test(arguments: [EpubReadingProgression.LTR, .RTL])
    func oneDragCrossesShortTitleInEitherDirection(_ direction: EpubReadingProgression) throws {
        let model = book(direction)
        let layout = try #require(EpubContinuousLayout(heights: [0: 1600, 1: 120, 2: 2400], anchor: 1,
                                                       origin: 0, viewport: 400, count: 3))
        let offsets: [CGFloat] = [-90, 0, 119, 120, 220, 120, 119, 0, -90]
        let sequence = offsets.compactMap { layout.location(at: $0, in: model)?.locator.href }
        #expect(sequence == ["a.xhtml", "title.xhtml", "title.xhtml", "b.xhtml", "b.xhtml", "b.xhtml",
                             "title.xhtml", "title.xhtml", "a.xhtml"])
        #expect(layout.window(at: -90) == 0...2)
        #expect(layout.location(at: 120, in: model)?.locator.locations.position == 6)
        #expect(layout.location(at: 120, in: model)?.locator.locations.totalProgression == 0.5)
        #expect(layout.location(at: 0, in: model)?.locator.locations.totalProgression == 0.4)
    }

    @Test func latePreloadCannotMoveVisibleTextOrBridgeMissingChapter() throws {
        let model = book()
        let early = try #require(EpubContinuousLayout(heights: [0: 1600, 2: 2000], anchor: 2,
                                                     origin: 0, viewport: 400, count: 3))
        let loaded = try #require(EpubContinuousLayout(heights: [0: 1600, 1: 110, 2: 2000], anchor: 2,
                                                      origin: 0, viewport: 400, count: 3))
        #expect(early.start == 0)
        #expect(loaded.start == -1710)
        #expect(early.location(at: 540, in: model) == loaded.location(at: 540, in: model))
        #expect(loaded.location(at: -111, in: model)?.locator.href == "a.xhtml")
        #expect(loaded.location(at: -110, in: model)?.locator.href == "title.xhtml")
    }

    @Test func tinySpineItemsHaveBoundedWindowAndNoDeadEnd() throws {
        let layout = try #require(EpubContinuousLayout(heights: Dictionary(uniqueKeysWithValues:
            (0..<100).map { ($0, CGFloat(1)) }), anchor: 50, origin: 0, viewport: 800, count: 100))
        let window = try #require(layout.window(at: 1))
        #expect(window == 48...56)
        #expect(layout.index(at: 800) == 54)
        #expect(layout.index(at: -800) == 46)
        #expect(layout.clamp(-50000) == layout.start)
        #expect(layout.clamp(50000) == layout.end - 800)
    }

    @Test func onlyTheLastMeasuredBottomCanFinish() throws {
        let model = book()
        let before = try #require(EpubContinuousLayout(heights: [0: 500, 1: 150], anchor: 1,
                                                      origin: 0, viewport: 400, count: 3))
        #expect(before.location(at: -250, in: model)?.isAtBookEnd == false)
        let loaded = try #require(EpubContinuousLayout(heights: [0: 500, 1: 150, 2: 100], anchor: 1,
                                                      origin: 0, viewport: 400, count: 3))
        #expect(loaded.location(at: -155, in: model)?.isAtBookEnd == false)
        #expect(loaded.location(at: -150, in: model)?.isAtBookEnd == true)
        #expect(loaded.location(at: -150, in: model)?.locator.href == "a.xhtml")
        #expect(loaded.location(at: -150, in: model, focused: 2)?.locator.href == "b.xhtml")
        #expect(loaded.location(at: -300, in: model, focused: 2)?.locator.href == "a.xhtml")
    }

    @MainActor @Test func saveReopenAndReflowInsideLastPosition() async throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        h.book.model = book()
        h.screen.bookProgress = h.book.model.buildEpubBookProgress()
        h.screen.pickPages(.Scroll)
        h.screen.touched(true)
        let layout = try #require(EpubContinuousLayout(heights: [1: 150, 2: 4000], anchor: 2,
                                                      origin: 0, viewport: 400, count: 3))
        let event = try #require(layout.location(at: 3200, in: h.book.model))
        try h.screen.acceptLocation(event)
        #expect(EpubContinuousLayout.scrollIdentifier(h.screen.currentLocator, in: h.book.model) == "epub-scroll-2")
        h.screen.leave()
        let progress = try #require(h.store.getProgress(item: h.screen.item))
        #expect(progress.page == 10)
        #expect(progress.percent == 0.9)
        #expect(!progress.isFinished)
        let saved = try #require(progress.toReadiumLocator())
        #expect(saved.href == "b.xhtml")
        #expect(saved.locations.progression == 0.8)
        let restored = EpubReaderScreenState(item: h.screen.item, scope: h.scope, sessionStore: h.store)
        defer { restored.dispose() }
        try restored.restore()
        let locator = try await restored.restoredLocator(h.book)
        #expect(locator == saved)
        let resized = try #require(EpubContinuousLayout(heights: [1: 180, 2: 4800], anchor: 2,
                                                       origin: 0, viewport: 400, count: 3))
        let offset = try #require(locator?.locations.progression) * 4800
        #expect(resized.location(at: offset, in: h.book.model) == event)
    }

    @MainActor @Test func leaveWhileDeceleratingFlushesTheUnreportedViewport() throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        h.book.model = book()
        h.screen.bookProgress = h.book.model.buildEpubBookProgress()
        h.screen.pickPages(.Scroll)
        h.screen.touched(true)
        let layout = try #require(EpubContinuousLayout(heights: [1: 150, 2: 4000], anchor: 2,
                                                      origin: 0, viewport: 400, count: 3))
        try h.screen.acceptLocation(#require(layout.location(at: -35, in: h.book.model)))
        h.navigator.visibleScrollLocation = layout.location(at: 120, in: h.book.model)
        h.screen.leave()
        let saved = try #require(h.store.getProgress(item: h.screen.item)?.toReadiumLocator())
        #expect(saved.href == "b.xhtml")
        #expect(saved.locations.progression == 0.03)
        #expect(EpubContinuousLayout.scrollIdentifier(h.screen.currentLocator, in: h.book.model) == "epub-scroll-2")

        h.navigator.visibleScrollLocation = nil
        h.navigator.scrollJumpPending = true
        h.screen.currentProgress = 1
        let count = h.store.writes.withLock { $0.count }
        h.screen.leave()
        #expect(h.store.writes.withLock { $0.count } == count)
    }

    @MainActor @Test func noteUsesTappedResourceEvenWhenPreviousChapterStillVisible() throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        let link = EpubLink(href: "notes.xhtml#n")
        h.screen.openLink(link, noteContent: "In place", sourceHref: "notes.xhtml")
        #expect(h.screen.footnote?.endnoteLink == nil)
        h.screen.openLink(link, noteContent: "Across chapters", sourceHref: "title.xhtml")
        #expect(h.screen.footnote?.endnoteLink == link)
    }

    @MainActor @Test func onlyReflowableScrollDropsThePrintedFrame() throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        h.screen.setPageNumbers(true)
        #expect(h.screen.showsPageFrame)
        let page = h.screen.contentInsets
        #expect(page == ReaderFrameInsets(top: 99, bottom: 74))
        h.screen.pickPages(.Scroll)
        #expect(h.screen.continuousReading)
        #expect(!h.screen.showsPageFrame)
        #expect(h.screen.contentInsets == h.screen.safeArea)
        h.screen.setPageNumbers(false)
        #expect(!h.screen.showsPageFrame)
        #expect(h.screen.contentInsets == h.screen.safeArea)
        h.screen.setPageNumbers(true)
        h.book.model.metadata.layout = .FIXED
        #expect(!h.screen.continuousReading)
        #expect(h.screen.showsPageFrame)
        #expect(h.screen.contentInsets == page)
        h.book.model.metadata.layout = .REFLOWABLE
        h.screen.pickPages(.Page)
        #expect(h.screen.contentInsets == page)
    }

    @MainActor @Test func scrollTapsToggleControlsEvenAtTheEdges() async throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        h.screen.pickPages(.Scroll)
        h.screen.hideChrome()
        for x: Float in [1, 196, 392] {
            try await h.screen.tap(x: x, width: 393)
            #expect(h.screen.overlay.isVisible)
            try await h.screen.tap(x: x, width: 393)
            #expect(!h.screen.overlay.isVisible)
        }
    }

    @Test func bookEdgesKeepTheFirstAndLastLinesClear() throws {
        let edges = EpubScrollEdges(height: 874, safeArea: .init(top: 62, bottom: 34))
        #expect(edges.top == 75)
        #expect(edges.bottom == 46)
        #expect(edges.viewport == 753)
        let layout = try #require(EpubContinuousLayout(heights: [0: 1400], anchor: 0,
                                                       origin: 0, viewport: edges.viewport, count: 1))
        #expect(layout.clamp(-1000) - edges.top == -75)
        #expect(layout.clamp(3000) - edges.top + 874 == 1446)
        let rotated = EpubScrollEdges(height: 402, safeArea: .init(bottom: 21, leading: 62, trailing: 62))
        #expect(rotated.viewport > 0)
    }

    @Test(arguments: [EpubReadingProgression.LTR, .RTL])
    func scrollingAcrossAChapterBreakDoesNotCreditBlankSpace(_ direction: EpubReadingProgression) throws {
        var model = book(direction)
        model.tableOfContents = [model.readingOrder[0], model.readingOrder[2]]
        let breaks = model.scrollChapterStarts(entries: model.buildEpubBookProgress().tocEntries)
        #expect(breaks == [2])
        let layout = try #require(EpubContinuousLayout(heights: [0: 700, 1: 500, 2: 900], anchor: 2,
            origin: 0, viewport: 500, count: 3, chapterStarts: breaks))
        #expect(layout.sections[1]?.upperBound == -121)
        #expect(layout.sections[0]?.upperBound == layout.sections[1]?.lowerBound)
        for offset: CGFloat in [-121, -70, -5, 0, -5, -70, -121] {
            let atGap = try #require(layout.location(at: offset, in: model))
            #expect(atGap.locator.href == "b.xhtml")
            #expect(atGap.locator.locations.progression == 0)
            #expect(atGap.locator.locations.totalProgression == 0.5)
            #expect(layout.window(at: offset)?.contains(1) == true)
        }
        #expect(layout.index(at: -150) == 1)
        #expect(layout.location(at: 225, in: model)?.locator.locations.progression == 0.25)
    }
}
