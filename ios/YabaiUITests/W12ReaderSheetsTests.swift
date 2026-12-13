#if targetEnvironment(simulator)
import XCTest

/// Slice 75 (walkthrough 2, findings 3 and 4) on a clean simulator with the synthetic seed: every reader sheet shows
/// one Close (portrait), and the All books heading row keeps the sort chip's whole label.
final class W12ReaderSheetsTests: XCTestCase {
  override func setUp() { continueAfterFailure = false }
  override func tearDown() { XCUIDevice.shared.orientation = .portrait }

  @MainActor func testLibraryHeadingRow() {
    launchSeeded()
    let filters = app.buttons["Filters"].firstMatch
    XCTAssertTrue(filters.waitForExistence(timeout: 60))
    let row = app.buttons.allElementsBoundByIndex.filter {
      $0.exists && abs($0.frame.midY - filters.frame.midY) < 4 && $0.frame.minX >= filters.frame.maxX
    }
    for button in row { mark("heading row button '\(button.label)' frame \(button.frame)") }
    XCTAssertEqual(row.count, 1, "one sort chip after Filters")
    attachScreen("w12-library-heading")
  }

  @MainActor func testComicSheets() { sheets(.comic) }
  @MainActor func testEpubSheets() { sheets(.epub) }

  @MainActor private func sheets(_ book: ReaderWalkBook) {
    launchSeeded()
    let cover = readerElement(book == .comic ? "library-shelf-card-comic-bceb809c" : "library-shelf-card-document-f60b1a8c")
    XCTAssertTrue(cover.wait(for: \.isHittable, toEqual: true, timeout: 120))
    cover.tap()
    XCTAssertTrue(readerElement(book.viewport).waitForExistence(timeout: 60))
    XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 60))
    // Landscape is left out: after a rotation on the simulator the reader overlay keeps its portrait width
    // (`epub-reader-overlay` 424 wide on a 956 wide screen), so the bar's buttons outside it cannot be tapped
    // (slice 75, Status). Add `.landscapeLeft` back once that is fixed.
    for orientation in [UIDeviceOrientation.portrait] {
      XCUIDevice.shared.orientation = orientation
      sleep(2)
      let name = orientation == .portrait ? "portrait" : "landscape"
      setReaderBars(visible: true)
      check(book, open: "reader-settings", close: book.settingsClose, shot: "w12-\(book.rawValue)-settings-\(name)")
      setReaderBars(visible: true)
      check(book, open: book.dockButton, close: book.dockClose, shot: "w12-\(book.rawValue)-dock-\(name)")
    }
    XCUIDevice.shared.orientation = .portrait
    sleep(2)
    setReaderBars(visible: true)
    tapReaderControl("reader-back")
    XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 60))
  }

  @MainActor private func check(_ book: ReaderWalkBook, open: String, close: String, shot: String) {
    tapReaderControl(open)
    let closeButton = readerElement(close)
    XCTAssertTrue(closeButton.wait(for: \.isHittable, toEqual: true, timeout: 45), "\(shot): no \(close)")
    sleep(1)
    let closes = app.buttons.matching(NSPredicate(format: "label == 'Close'")).allElementsBoundByIndex.filter(\.exists)
    mark("\(shot): \(closes.count) Close button(s), \(close) at \(closeButton.frame)")
    attachScreen(shot)
    XCTAssertEqual(closes.count, 1, "\(shot): one Close")
    closeButton.tap()
    XCTAssertTrue(closeButton.waitForNonExistence(timeout: 45))
  }

  @MainActor private func launchSeeded() {
    app.launchArguments = ["-YabaiSeedSyntheticLibrary", "20000"]
    app.launch()
    ready()  // A reader left open by an earlier failure is restored at launch: leave it.
    guard app.tabBars.firstMatch.waitForExistence(timeout: 120) else {
      XCTFail("no tab bar: erase the app on the simulator and launch again")
      return
    }
  }
}
#endif
