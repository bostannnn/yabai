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
    screen.configure(window: .init(width: 852, height: 393), safeArea: .init(), appBackgroundIsLight: true)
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
