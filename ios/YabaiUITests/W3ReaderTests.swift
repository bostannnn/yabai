import XCTest

/// The readers, on books already in progress: open, show the bars, open the panels, turn two pages
/// forward and two back (the place ends where it began), leave.
final class W3ReaderTests: XCTestCase {
  override func setUp() { continueAfterFailure = true }

  @MainActor
  private func readerVisit(_ prefix: String) {
    sleep(3)
    look("\(prefix)-opened")
    tapAt(0.5, 0.5, "middle (bars)")
    sleep(1)
    look("\(prefix)-bars")
    // The bar buttons carry no accessibility labels (finding), so they are tapped by place:
    // the top bar's end button (settings) and the dock's start button (contents or pages).
    tapAt(0.92, 0.105, "top bar end button (settings)")
    sleep(2)
    look("\(prefix)-panel-settings")
    backOrClose()
    sleep(1)
    tapAt(0.5, 0.5, "middle (bars)")
    sleep(1)
    tapAt(0.07, 0.925, "dock start button (contents/pages)")
    sleep(2)
    look("\(prefix)-panel-dock")
    backOrClose()
    sleep(1)
    attachScreen("\(prefix)-after-panels")
    sleep(1)
    mark("\(prefix) turn forward start")
    tapAt(0.9, 0.5, "right zone")
    sleep(2)
    attachScreen("\(prefix)-turn-1")
    tapAt(0.9, 0.5, "right zone")
    sleep(2)
    mark("\(prefix) turn back start")
    tapAt(0.12, 0.5, "left zone")
    sleep(2)
    tapAt(0.12, 0.5, "left zone")
    sleep(2)
    attachScreen("\(prefix)-turned-back")
    mark("\(prefix) swipe forward start")
    app.swipeLeft()
    sleep(2)
    attachScreen("\(prefix)-swiped")
    app.swipeRight()
    sleep(2)
    mark("\(prefix) swipe back end")
    // Leave through the bar's Back.
    tapAt(0.5, 0.5, "middle (bars)")
    sleep(1)
    attachScreen("\(prefix)-before-leave")
    let leaveStart = Date()
    tapAt(0.08, 0.105, "reader Back arrow")
    _ = app.tabBars.firstMatch.waitForExistence(timeout: 20)
    mark(String(format: "TIME %@ leave %.0f ms", prefix, Date().timeIntervalSince(leaveStart) * 1000))
    sleep(2)
    attachScreen("\(prefix)-left")
  }

  @MainActor func test1Epub() {
    ready()
    toTop()
    let start = Date()
    tapIf(button("Continue"), "reading card Continue (EPUB)")
    _ = app.otherElements["epub-reader-viewport"].waitForExistence(timeout: 30)
    mark(String(format: "TIME epub open (viewport exists) %.0f ms", Date().timeIntervalSince(start) * 1000))
    readerVisit("w3-epub")
  }

  @MainActor func test2Comic() {
    ready()
    toTop()
    pickSource("Kavita", from: "Grimmory")
    sleep(3)
    look("w3-kavita-home")
    // The reading card is the comic read last.
    let cardStart = Date()
    tapIf(button("Continue"), "reading card Continue (Kavita)")
    let gone = NSPredicate(format: "exists == false")
    expectation(for: gone, evaluatedWith: app.tabBars.firstMatch)
    waitForExpectations(timeout: 30)
    mark(String(format: "TIME comic open (tab bar gone) %.0f ms", Date().timeIntervalSince(cardStart) * 1000))
    readerVisit("w3-comic")
  }

  @MainActor func test3KavitaSeries() {
    ready()
    toTop()
    let scroll = app.scrollViews.firstMatch
    scroll.swipeUp()
    sleep(1)
    attachScreen("w3-kavita-grid")
    let firstCard = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-'")).firstMatch
    let start = Date()
    tapIf(firstCard, "first Kavita grid card")
    sleep(3)
    mark(String(format: "TIME series/book open +3s %.0f ms", Date().timeIntervalSince(start) * 1000))
    look("w3-kavita-series")
    app.swipeUp()
    sleep(1)
    attachScreen("w3-kavita-series-scrolled")
    backOrClose()
    sleep(2)
    attachScreen("w3-kavita-after-series")
  }

  @MainActor func test9BackToGrimmory() {
    ready()
    toTop()
    pickSource("Grimmory", from: "Kavita")
    sleep(3)
    attachScreen("w3-back-on-grimmory")
  }
}
