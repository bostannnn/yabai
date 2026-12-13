#if targetEnvironment(simulator)
import XCTest

/// Line 76's measurements on the simulator with the seeded library (`-YabaiSeedSyntheticLibrary 20000`):
/// app CPU and retired instructions for reader page turns. Read the metrics from the result bundle
/// (`xcrun xcresulttool get test-results metrics`), as for W9; compare instructions, since CPU time moves with
/// the Mac's load. The scroll is W9's `testScrollAllBooks`. The simulator draws no shelf-title text on the
/// app's CPU, so the Kavita marquee (walkthrough 2, finding 8) is checked on the phone, not here.
final class W12SimulatorSpeedTests: XCTestCase {
  override func setUp() { continueAfterFailure = false }

  private var measureOptions: XCTMeasureOptions {
    let options = XCTMeasureOptions()
    options.iterationCount = 3
    options.invocationOptions = [.manuallyStart]
    return options
  }

  /// Six right-zone taps forward and six left-zone taps back per iteration, a second apart, bars hidden.
  @MainActor func testEpubTurns() { turns(.epub) }
  @MainActor func testComicTurns() { turns(.comic) }

  @MainActor private func turns(_ book: ReaderWalkBook) {
    let app = self.app
    app.launchArguments = ["-YabaiSeedSyntheticLibrary", "20000"]
    app.launch()
    let tabs = app.tabBars.firstMatch
    leaveRestoredReader()
    let cover = readerElement(
      book == .comic ? "library-shelf-card-comic-bceb809c" : "library-shelf-card-document-f60b1a8c")
    XCTAssertTrue(tabs.waitForExistence(timeout: 120))
    showSource("Local")
    guard cover.waitForExistence(timeout: 30) else {
      XCTFail("the seeded books are missing: erase the app on the simulator and launch again")
      return
    }
    XCTAssertTrue(cover.wait(for: \.isHittable, toEqual: true, timeout: 120))
    // Let the launch recompute of the 20,000-item catalog settle (line 66).
    sleep(20)
    cover.tap()
    XCTAssertTrue(readerElement(book.viewport).waitForExistence(timeout: 180))
    XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 60))
    XCTAssertTrue(tabs.waitForNonExistence(timeout: 45))
    setReaderBars(visible: false)
    sleep(5)
    let forward: CGFloat = 0.9
    let backward: CGFloat = 0.1
    measure(metrics: [XCTCPUMetric(application: app)], options: measureOptions) {
      self.startMeasuring()
      for _ in 0..<6 {
        self.tapAt(forward, 0.5, "turn forward")
        sleep(1)
      }
      for _ in 0..<6 {
        self.tapAt(backward, 0.5, "turn back")
        sleep(1)
      }
    }
    setReaderBars(visible: true)
    tapReaderControl("reader-back")
    XCTAssertTrue(tabs.waitForExistence(timeout: 60))
  }

  /// A failed run can leave a book open, and the app relaunches into it.
  @MainActor private func leaveRestoredReader() {
    let tabs = app.tabBars.firstMatch
    // The tab bar can stay in the tree under a reader, so look for the reader itself.
    let reader = app.descendants(matching: .any).matching(
      NSPredicate(format: "identifier ENDSWITH %@", "-reader-viewport")).firstMatch
    let deadline = Date().addingTimeInterval(120)
    while Date() < deadline && !tabs.exists && !reader.exists { sleep(1) }
    guard reader.waitForExistence(timeout: 10) else { return }
    setReaderBars(visible: true)
    tapReaderControl("reader-back")
    XCTAssertTrue(reader.waitForNonExistence(timeout: 120))
  }

  /// The library's source button is labelled with the shown source; the route survives relaunches.
  @MainActor private func showSource(_ name: String) {
    if button(name).waitForExistence(timeout: 10) { return }
    let current = ["Local", "Kavita", "Grimmory"].first { button($0).exists } ?? "Kavita"
    pickSource(name, from: current)
    XCTAssertTrue(button(name).waitForExistence(timeout: 20), "the library did not switch to \(name)")
  }
}
#endif
