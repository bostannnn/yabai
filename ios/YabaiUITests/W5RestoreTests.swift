import XCTest

/// Puts the EPUB back on the page it was on before the walkthrough (151 of 408): the walkthrough's
/// left-zone taps and the left-edge swipe each turned it one page back. The reader is open with its
/// bars showing; one forward turn, then the bar's Back arrow.
final class W5RestoreTests: XCTestCase {
  override func setUp() { continueAfterFailure = true }

  @MainActor func test2EpubForwardOneAndBack() {
    app.activate()
    sleep(2)
    attachScreen("w5b-before")
    tapAt(0.9, 0.5, "right zone")
    sleep(3)
    attachScreen("w5b-after-one")
    tapAt(0.08, 0.105, "Back arrow")
    let ok = app.tabBars.firstMatch.waitForExistence(timeout: 15)
    mark("back arrow leaves: \(ok)")
    sleep(2)
    attachScreen("w5b-after-leave")
  }
}
