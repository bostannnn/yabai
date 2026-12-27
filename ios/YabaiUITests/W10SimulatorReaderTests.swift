#if targetEnvironment(simulator)
import XCTest

/// Use a clean simulator. The reading card can change after any visit, so target each
/// imported file's grid tile, independent of which book leads the pile.
final class W10SimulatorReaderTests: XCTestCase {
  override func setUp() { continueAfterFailure = false }

  @MainActor func testComicAfterPanels() { visit(.comic, panels: true) }
  @MainActor func testComicWithoutPanels() { visit(.comic, panels: false) }
  @MainActor func testEpubAfterPanels() { visit(.epub, panels: true) }
  @MainActor func testEpubWithoutPanels() { visit(.epub, panels: false) }

  @MainActor private func visit(_ book: ReaderWalkBook, panels: Bool) {
    let app = self.app
    app.launchArguments = ["-YabaiSeedSyntheticLibrary", "20000"]
    app.launch()
    let tabs = app.tabBars.firstMatch
    let comic = readerElement("library-grid-card-comic-bceb809c")
    let epub = readerElement("library-grid-card-document-f60b1a8c")
    XCTAssertTrue(tabs.waitForExistence(timeout: 120))
    foldLibraryList()
    guard comic.waitForExistence(timeout: 15),
      epub.waitForExistence(timeout: 15) else {
      XCTFail("the seeded books are missing: erase the app on the simulator and launch again")
      return
    }
    let cover = book == .comic ? comic : epub
    XCTAssertTrue(cover.wait(for: \.isHittable, toEqual: true, timeout: 120))
    cover.tap()
    XCTAssertTrue(readerElement(book.viewport).waitForExistence(timeout: 60))
    XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 60))
    XCTAssertTrue(tabs.waitForNonExistence(timeout: 45))

    // Exercise the same middle taps in both runs, including when the bars start visible.
    setReaderBars(visible: false)
    setReaderBars(visible: true)
    XCTAssertTrue(readerElement("reader-page-slider").waitForExistence(timeout: 45))
    if panels {
      openAndClose("reader-settings", close: book.settingsClose)
      setReaderBars(visible: true)
      openAndClose(book.dockButton, close: book.dockClose)
    }
    setReaderBars(visible: false)
    let options = XCTMeasureOptions()
    options.iterationCount = 3
    measure(metrics: [XCTCPUMetric(application: app)], options: options) {
      sleep(8)
    }

    setReaderBars(visible: true)
    let back = readerElement("reader-back")
    let start = ProcessInfo.processInfo.systemUptime
    back.tap()
    let returned = tabs.waitForExistence(timeout: 60)
    let milliseconds = (ProcessInfo.processInfo.systemUptime - start) * 1000
    print("MEASURE \(book.rawValue) panels=\(panels) leaveMs=\(Int(milliseconds.rounded())) tabBar=\(returned)")
    XCTAssertTrue(returned)
  }

  @MainActor private func openAndClose(_ button: String, close: String) {
    tapReaderControl(button)
    tapReaderControl(close)
    XCTAssertTrue(readerElement(close).waitForNonExistence(timeout: 45))
  }
}
#endif
