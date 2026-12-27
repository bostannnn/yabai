import CoreModel
import FeatureReaderCore
import Foundation
import Testing
@testable import FeatureReaderEPUB

@MainActor private final class DeferredBook: EpubPublicationServing {
    let full = EpubFakePublication().model
    var model: EpubPublicationModel
    let gate = AsyncStream<Void>.makeStream()
    var loads = 0
    var cancelled = false
    var links: [EpubLink] = []
    var percentages: [Double] = []

    init() { model = EpubPublicationModel(readingOrder: full.readingOrder) }

    var deferredProgress: (@MainActor () async throws -> EpubBookProgress)? {
        {
            self.loads += 1
            for await _ in self.gate.stream { break }
            self.cancelled = Task.isCancelled
            try Task.checkCancellation()
            self.model = self.full
            return self.full.buildEpubBookProgress()
        }
    }

    func locate(_ link: EpubLink) async throws -> EpubLocator? {
        links.append(link)
        return EpubLocator(href: link.href, mediaType: "application/xhtml+xml", locations: .init(progression: 0))
    }
    func loadProgression(_ progression: Double) async throws { percentages.append(progression) }
    func footnote(_ link: EpubLink) async throws -> EpubFootnoteContent? { nil }
    func close() { gate.continuation.finish() }
}

@MainActor struct EpubDeferredProgressTests {
    private func reader(_ book: DeferredBook, _ store: EpubScreenStore) -> EpubReaderScreenState {
        EpubReaderScreenState(item: epubScreenItem(), scope: ReaderTaskScope(), sessionStore: store,
            documentUri: URL(fileURLWithPath: "/book.epub"), opener: { _, _, _ in .Ready(publication: book) })
    }

    @Test(arguments: [EpubReaderLayoutMode.SinglePage, .Scroll])
    func opensBeforeProgressAndRefreshesVisiblePage(_ mode: EpubReaderLayoutMode) async throws {
        let book = DeferredBook(), store = EpubScreenStore(), screen = reader(book, store)
        defer { screen.dispose(); screen.scope.cancel() }
        let saved = epubScreenLocator(6)
        store.progressByItemIdFlow.set([screen.item.id: .init(itemId: screen.item.id, locatorType: .CFI,
            page: 6, cfi: try saved.jsonString(), percent: 0.5)])
        store.updateSession(itemId: screen.item.id, pageCount: nil, preferences: buildEpubPreferencesMap(
            EpubReaderPreferences(layoutMode: mode, layoutModeOverride: true)))
        try await screen.open()
        #expect(screen.initialLocator == saved)
        #expect(book.links.isEmpty && book.percentages.isEmpty)
        #expect(book.loads == 0)
        #expect(screen.bookProgress.pageCount == 0)
        let driver = EpubFakeNavigator()
        driver.paginated = mode != .Scroll
        screen.attach(driver)
        let page = EpubResourcePage(pageIndex: 1, totalPages: mode == .Scroll ? nil : 3)
        let event = EpubNavigatorLocation(locator: saved, page: page, isAtBookEnd: false)
        try screen.acceptLocation(event)
        #expect(screen.openingStatus == .Open)
        #expect(screen.bookProgress.tocEntries.isEmpty)
        #expect(!screen.showsPageFrame)
        let latest = EpubNavigatorLocation(locator: epubScreenLocator(7), page: page, isAtBookEnd: false)
        if mode == .Scroll { driver.visibleScrollLocation = latest }
        else { try screen.acceptLocation(latest) }
        book.gate.continuation.finish()
        try await epubEventually { screen.bookProgress.pageCount == 10 }
        #expect(book.loads == 1)
        #expect(screen.bookProgress == book.full.buildEpubBookProgress())
        #expect(screen.pageCount == 10 && screen.currentPage == 7)
        #expect(screen.currentProgress == 0.6)
        #expect(screen.currentChapter?.title == "Chapter One")
        #expect(driver.moves.isEmpty)
        #expect(store.writes.withLock { $0.isEmpty })
    }

    @Test func resolvesOnlyTheSavedSpineLink() async throws {
        let book = DeferredBook(), store = EpubScreenStore(), screen = reader(book, store)
        defer { screen.dispose(); screen.scope.cancel() }
        store.progressByItemIdFlow.set([screen.item.id: .init(itemId: screen.item.id, locatorType: .PAGE, page: 1, percent: 0.9)])
        try await screen.open()
        #expect(screen.initialLocator?.href == "notes.xhtml")
        #expect(book.links == [EpubLink(href: "notes.xhtml")])
        #expect(book.percentages.isEmpty)
    }

    @Test func earlySaveAndEndLeaveStoredPlaceAlone() async throws {
        let book = DeferredBook(), store = EpubScreenStore(), screen = reader(book, store)
        defer { screen.dispose(); screen.scope.cancel() }
        let saved = ReaderProgressSnapshot(itemId: screen.item.id, locatorType: .CFI, page: 6,
            cfi: try epubScreenLocator(6).jsonString(), percent: 0.5)
        store.progressByItemIdFlow.set([screen.item.id: saved])
        store.updateSession(itemId: screen.item.id, pageCount: 10, preferences: [:])
        try await screen.open()
        let page = EpubResourcePage(pageIndex: 0, totalPages: nil)
        try screen.acceptLocation(.init(locator: epubScreenLocator(6), page: page, isAtBookEnd: false))
        screen.readerTouched = true
        try screen.acceptLocation(.init(locator: epubScreenLocator(), page: page, isAtBookEnd: false))
        try screen.persist()
        try screen.acceptLocation(.init(locator: epubScreenLocator(10, href: "notes.xhtml"), page: page, isAtBookEnd: true))
        #expect(!screen.canFinishBook)
        screen.finishBook()
        screen.leave()
        #expect(store.writes.withLock { $0.isEmpty })
        #expect(store.getProgress(item: screen.item) == saved)
        #expect(store.getSession(item: screen.item)?.pageCount == 10)
    }

    @Test func turnWhileLoadingCanBeSavedOnceReady() async throws {
        let book = DeferredBook(), store = EpubScreenStore(), screen = reader(book, store)
        defer { screen.dispose(); screen.scope.cancel() }
        screen.lifecycle.appear()
        try await screen.open()
        try screen.acceptLocation(.init(locator: epubScreenLocator(), page: .init(pageIndex: 0, totalPages: 5), isAtBookEnd: false))
        screen.readerTouched = true
        try screen.acceptLocation(.init(locator: epubScreenLocator(3), page: .init(pageIndex: 1, totalPages: 5), isAtBookEnd: false))
        screen.lifecycle.background()
        #expect(store.writes.withLock { $0.isEmpty })
        screen.lifecycle.foreground()
        book.gate.continuation.finish()
        try await epubEventually { screen.bookProgress.pageCount == 10 }
        screen.lifecycle.close()
        let stored = try #require(store.getProgress(item: screen.item))
        #expect(stored.page == 3 && stored.percent == 0.2 && !stored.isFinished)
    }

    @Test func closingCancelsPreparation() async throws {
        let book = DeferredBook(), store = EpubScreenStore(), screen = reader(book, store)
        defer { screen.dispose(); screen.scope.cancel() }
        screen.lifecycle.appear()
        try await screen.open()
        try screen.acceptLocation(.init(locator: epubScreenLocator(), page: .init(pageIndex: 0, totalPages: 3), isAtBookEnd: false))
        try await epubEventually { book.loads == 1 }
        screen.lifecycle.close()
        try await epubEventually { book.cancelled }
        #expect(screen.bookProgress.pageCount == 0)
        #expect(screen.lastError == nil)
    }
}

#if canImport(ReadiumShared)
import ReadiumShared

struct EpubDeferredAdapterTests {
    @Test func adapterDefersConversionsAndResolvesOnlyContents() async throws {
        let first = ReadiumShared.Link(href: "chapter.xhtml", mediaType: ReadiumShared.MediaType("application/xhtml+xml"))
        let second = ReadiumShared.Link(href: "notes.xhtml", mediaType: first.mediaType)
        let note = ReadiumShared.Link(href: "notes.xhtml#n", title: "Notes")
        let contents = ReadiumShared.Link(href: first.href, title: "Chapter", children: [note])
        let manifest = ReadiumShared.Manifest(readingOrder: [first, second], tableOfContents: [contents])
        let groups = [[epubScreenLocator(1), epubScreenLocator(2)], [epubScreenLocator(3, href: second.href)]]
        let positions = try groups.map { try $0.map(ReadiumEpubAdapter.readiumLocator) }
        let publication = ReadiumShared.Publication(manifest: manifest, servicesBuilder: .init(
            positions: InMemoryPositionsService.makeFactory(positionsByReadingOrder: positions)))
        let adapter = try await ReadiumEpubAdapter.make(publication: publication)
        defer { adapter.close() }
        #expect(adapter.model.positionsByReadingOrder.isEmpty)
        #expect(adapter.model.linkLocators.isEmpty)
        #expect(adapter.model.tableOfContents.isEmpty)

        var eager = adapter.model
        eager.positionsByReadingOrder = groups
        eager.tableOfContents = [ReadiumEpubAdapter.epubLink(contents)]
        for link in [first, second, contents, note] {
            let locator = await publication.locate(link)
            eager.linkLocators.append(.init(link: ReadiumEpubAdapter.epubLink(link),
                                            locator: try locator.map(ReadiumEpubAdapter.epubLocator)))
        }
        let progress = try await adapter.prepareProgress()
        #expect(progress == eager.buildEpubBookProgress())
        #expect(adapter.model.positionsByReadingOrder == groups)
        #expect(adapter.model.linkLocators == Array(eager.linkLocators.suffix(2)))
    }
}
#endif
