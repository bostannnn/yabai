#if targetEnvironment(simulator)
import XCTest

/// A clean simulator with the synthetic eight-file EPUB, initially at the start of chapter 3.
final class W13ContinuousReaderTests: XCTestCase {
  override func setUp() { continueAfterFailure = false }

  @MainActor private func openBook() {
    XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 120))
    foldLibraryList()
    tapReaderControl("library-grid-card-document-f60b1a8c")
    XCTAssertTrue(readerElement(ReaderWalkBook.epub.viewport).waitForExistence(timeout: 60))
    XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 60))
    setReaderBars(visible: true)
  }

  @MainActor private func choose(_ label: String) {
    let control = button(label)
    XCTAssertTrue(control.wait(for: \.isHittable, toEqual: true, timeout: 10), label)
    control.tap()
  }

  @MainActor private func checkSize(_ percent: Int) {
    XCTAssertTrue(app.staticTexts["\(percent)%"].firstMatch.waitForExistence(timeout: 8))
  }

  @MainActor private func drag(to chapter: Int, forward: Bool) {
    let target = readerElement("epub-scroll-\(chapter)")
    // Hold at the end so momentum cannot carry the viewport past the chapter under test.
    let start = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: forward ? 0.72 : 0.28))
    let end = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: forward ? 0.28 : 0.72))
    for _ in 0..<24 {
      start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0.2)
      if target.waitForExistence(timeout: 0.5) { return }
    }
    XCTFail("No vertical transition to chapter index \(chapter)")
  }

  @MainActor func testContinuousScrollAndCustomSizeSurviveReopen() {
    XCUIDevice.shared.orientation = .portrait
    app.launchArguments = ["-YabaiSeedSyntheticLibrary", "20000", "-YabaiShortEpubChapter"]
    app.launch()
    openBook()
    tapReaderControl("reader-settings")
    choose("Text")
    choose("Custom")
    checkSize(100)
    choose("Increase Text size")
    checkSize(105)
    choose("Increase Text size")
    checkSize(110)
    choose("Decrease Text size")
    checkSize(105)
    choose("Layout")
    choose("Scroll")
    tapReaderControl(ReaderWalkBook.epub.settingsClose)
    setReaderBars(visible: false)
    XCTAssertTrue(readerElement("epub-scroll-2").waitForExistence(timeout: 20))
    drag(to: 1, forward: false)
    drag(to: 2, forward: true)
    // Chapter 4 fits on screen with its neighbours, so it may never lead the viewport.
    drag(to: 4, forward: true)
    attachScreen("continuous-chapter-5")
    setReaderBars(visible: true)
    tapReaderControl("reader-back")
    XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 60))
    app.terminate()
    app.launch()
    openBook()
    XCTAssertTrue(readerElement("epub-scroll-4").waitForExistence(timeout: 20))
    tapReaderControl("reader-settings")
    choose("Text")
    checkSize(105)
    tapReaderControl(ReaderWalkBook.epub.settingsClose)
    tapReaderControl("reader-back")
  }
}
#endif
