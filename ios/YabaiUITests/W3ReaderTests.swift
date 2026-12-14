import XCTest

/// The readers, on books already in progress: open, show the bars, open the panels, turn two pages
/// forward and two back (the place ends where it began), leave.
final class W3ReaderTests: XCTestCase {
  override func setUp() { continueAfterFailure = true }

  @MainActor
  private func readerVisit(_ book: ReaderWalkBook) {
    let prefix = "w3-\(book.rawValue)"
    sleep(3)
    look("\(prefix)-opened")
    setReaderBars(visible: true)
    look("\(prefix)-bars")
    tapReaderControl("reader-settings")
    sleep(2)
    look("\(prefix)-panel-settings")
    tapReaderControl(book.settingsClose)
    setReaderBars(visible: true)
    tapReaderControl(book.dockButton)
    sleep(2)
    look("\(prefix)-panel-dock")
    tapReaderControl(book.dockClose)
    setReaderBars(visible: false)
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
    setReaderBars(visible: true)
    sleep(1)
    attachScreen("\(prefix)-before-leave")
    let leaveStart = Date()
    tapReaderControl("reader-back")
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
    readerVisit(.epub)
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
    readerVisit(.comic)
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
