@testable import FeatureReaderCore
import Testing
@testable import FeatureReaderEPUB

@MainActor @Test func epubSliderTurnsThroughTheNavigatorInReadingOrder() async throws {
    let harness = try EpubScreenHarness()
    defer { harness.close() }
    harness.navigator.effectiveReadingProgression = .RTL
    let chrome = EpubReaderChrome(screen: harness.screen)
    chrome.slider.adjust(.increment)
    try await epubEventually { harness.navigator.moves.count == 1 }
    #expect(harness.screen.currentPage == 2)
    chrome.slider.adjust(.decrement)
    try await epubEventually { harness.navigator.moves.count == 2 }
    #expect(harness.screen.currentPage == 1)
    #expect(harness.book.requested.isEmpty)
}

@MainActor @Test(arguments: [EpubReadingProgression.LTR, .RTL])
func epubSliderSpeaksDistinctVisibleFramePositionsInReadingOrder(direction: EpubReadingProgression) throws {
    let harness = try EpubScreenHarness()
    defer { harness.close() }
    harness.book.model.metadata.readingProgression = direction
    harness.navigator.effectiveReadingProgression = direction
    let screen = harness.screen
    let chrome = EpubReaderChrome(screen: screen)
    screen.configure(window: .init(width: 1180, height: 820), safeArea: .init(), appBackgroundIsLight: true)
    #expect(screen.preferences.layoutMode == .DoublePage)
    func update(_ position: Int, blank: Bool = false) throws {
        try screen.acceptLocation(.init(locator: epubScreenLocator(position),
            page: .init(pageIndex: 0, totalPages: 2, isSecondColumnBlank: blank), isAtBookEnd: false))
    }
    try update(1)
    #expect(screen.secondSpreadPage == 3)
    #expect(chrome.slider.pageValue == "Pages 1–3 of 10")
    #expect(chrome.slider.positionLabel == "p. 1 / 10")
    try update(1, blank: true)
    #expect(chrome.slider.pageValue == "Page 1 of 10")
    try update(9)
    #expect(screen.secondSpreadPage == 9)
    #expect(chrome.slider.pageValue == "Page 9 of 10")
    try update(1)
    harness.book.model.metadata.layout = .FIXED
    #expect(chrome.slider.pageValue == "Page 1 of 10")
    harness.book.model.metadata.layout = .REFLOWABLE
    screen.configure(window: .init(width: 393, height: 852), safeArea: .init(), appBackgroundIsLight: true)
    #expect(chrome.slider.pageValue == "Page 1 of 10")
}

@MainActor @Test func previewAndConfirmedReaderPositionUseTheSameChapterAndPage() throws {
    let harness = try EpubScreenHarness()
    defer { harness.close() }
    let screen = harness.screen
    screen.pickPages(.Scroll)
    let chapters = (1...10).map { EpubLink(href: "ch\($0).xhtml", title: "Title \($0)") }
    let groups: [[EpubLocator]] = (1...10).map { page in
        var locator = epubScreenLocator(page, href: chapters[page - 1].href)
        locator.locations.totalProgression = Double(page - 1) / 10
        return [locator]
    }
    harness.book.model = .init(readingOrder: chapters, tableOfContents: chapters, positionsByReadingOrder: groups)
    screen.bookProgress = harness.book.model.buildEpubBookProgress()
    func show(_ page: Int) throws {
        try screen.acceptLocation(.init(locator: groups[page - 1][0], page: .init(pageIndex: 0, totalPages: nil), isAtBookEnd: false))
    }
    try show(5)
    let start = screen.chromePosition(preview: nil)
    #expect(start.counter == "5 / 10")
    #expect(start.progress == 0.4)
    #expect(start.subtitle == "Chapter 5 · Title 5")
    let dragged = screen.chromePosition(preview: 0.72)
    #expect(dragged.counter == "8 / 10")
    #expect(dragged.active?.link == chapters[7])
    #expect(dragged.subtitle == "Chapter 8 · Title 8")
    #expect(screen.currentProgress == 0.4)
    #expect(screen.currentPage == 5)
    try show(6)
    let jump = screen.chromePosition(preview: nil)
    #expect(jump.counter == "6 / 10")
    #expect(jump.progress == 0.5)
    #expect(jump.active?.link == chapters[5])
    try show(10)
    #expect(screen.chromePosition(preview: nil).progress == 0.9)
}

@MainActor @Test func aLongChildTitleStaysSelectedUnderItsParent() throws {
    let harness = try EpubScreenHarness()
    defer { harness.close() }
    let child = EpubLink(href: "notes.xhtml", title: String(repeating: "An unusually long chapter name ", count: 8))
    var parent = EpubLink(href: "chapter.xhtml", title: "What the Ferryman Said")
    parent.children = [child]
    harness.book.model.tableOfContents = [parent, .init(href: "end.xhtml", title: "Meridian")]
    let screen = harness.screen
    screen.bookProgress = harness.book.model.buildEpubBookProgress()
    try screen.acceptLocation(.init(locator: epubScreenLocator(10, href: child.href),
        page: .init(pageIndex: 0, totalPages: nil), isAtBookEnd: false))
    let position = screen.chromePosition(preview: nil)
    #expect(position.active?.title == child.title)
    #expect(position.active?.depth == 1)
    #expect(position.chapter == .init(index: 1, count: 2))
    let expectedTitle = Array(repeating: "An unusually long chapter name", count: 8).joined(separator: " ")
    #expect(position.subtitle == "Chapter 1 · " + expectedTitle)
}
