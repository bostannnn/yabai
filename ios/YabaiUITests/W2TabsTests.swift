import XCTest

/// Lists, Journal and Settings: look at each, open the first pages, no changes.
final class W2TabsTests: XCTestCase {
  override func setUp() { continueAfterFailure = true }

  @MainActor func test1Lists() {
    ready()
    tapIf(tab("Lists"), "Lists tab")
    sleep(3)
    look("w2-lists")
    app.swipeUp()
    sleep(1)
    attachScreen("w2-lists-scrolled")
  }

  @MainActor func test2Journal() {
    ready()
    tapIf(tab("Journal"), "Journal tab")
    sleep(3)
    look("w2-journal")
    app.swipeUp()
    sleep(1)
    attachScreen("w2-journal-scrolled")
    app.swipeUp()
    sleep(1)
    attachScreen("w2-journal-scrolled-2")
  }

  @MainActor func test3Settings() {
    ready()
    tapIf(tab("Settings"), "Settings tab")
    sleep(2)
    look("w2-settings")
    app.swipeUp()
    sleep(1)
    attachScreen("w2-settings-scrolled")
    tapIf(tab("Library"), "Library tab")
  }
}
