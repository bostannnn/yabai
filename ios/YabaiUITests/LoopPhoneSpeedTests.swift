#if !targetEnvironment(simulator)
import XCTest

/// The speed of the installed app on the owner's own phone, with their books. It only looks: it opens no book and no
/// search result and changes nothing; the library shown at the start is shown again at the end. Run single tests by name.
/// `XCTHitchMetric` always answered 0 for this app (29 December 2026), also while the system counted dropped frames, so
/// scrolling goes by the system's own count, and everything else by a recording (Time Profiler, all processes)
/// made while the test runs.
@MainActor
final class LoopPhoneSpeedTests: XCTestCase {
  override func setUp() async throws { continueAfterFailure = true }

  private func pause(_ seconds: Double) { RunLoop.current.run(until: Date().addingTimeInterval(seconds)) }

  private func freshStart() {
    app.terminate()
    pause(1)
    app.launch()
    XCTAssertTrue(readerElement("loop-dock-library").waitForExistence(timeout: 30) || app.tabBars.firstMatch.exists)
    pause(3)
  }

  private func options(_ times: Int) -> XCTMeasureOptions {
    let options = XCTMeasureOptions()
    options.iterationCount = times
    return options
  }

  func testStart() {
    app.terminate()
    measure(metrics: [XCTApplicationLaunchMetric(waitUntilResponsive: true)], options: options(5)) { app.launch() }
  }

  // MARK: Scrolling

  private func scroll(_ page: String) {
    freshStart()
    if page != "Library" { tab(page).tap(); pause(2) }
    measure(metrics: [XCTOSSignpostMetric.scrollingAndDecelerationMetric], options: options(3)) {
      for _ in 0..<2 { app.swipeUp(velocity: .fast) }
      for _ in 0..<2 { app.swipeDown(velocity: .fast) }
    }
  }

  func testScrollLibrary() { scroll("Library") }
  func testScrollLists() { scroll("Lists") }
  func testScrollJournal() { scroll("Journal") }

  // MARK: Everything else, for a recording

  /// Each page and back, marked with its time.
  func testTabs() {
    freshStart()
    for name in ["Lists", "Journal", "Settings", "Library", "Lists", "Journal", "Library"] {
      let item = tab(name)
      mark("tab \(name)")
      item.tap()
      pause(0.7)
    }
  }

  /// The books in front turned and turned back, then a search letter by letter.
  func testPileAndSearch() {
    freshStart()
    for turn in 1...3 { mark("pile \(turn)"); libraryPileElement.swipeLeft(velocity: .fast) }
    for turn in 1...3 { mark("pile back \(turn)"); libraryPileElement.swipeRight(velocity: .fast) }
    button("library-search").tap()
    let field = app.textFields["library-search-field"].firstMatch
    XCTAssertTrue(field.waitForExistence(timeout: 10))
    for letter in ["c", "a", "f", "e"] { mark("letter \(letter)"); field.typeText(letter) }
    pause(1)
    attachScreen("search-cafe")
    mark("cancel the search")
    button("search-cancel").tap()
    pause(1)
  }

  /// The first touch after a start is the other library, then back, twice.
  func testFirstTaps() {
    freshStart()
    let sources = ["Grimmory", "Kavita"]
    guard let mine = sources.first(where: { button($0).exists }), let other = sources.first(where: { $0 != mine })
    else { return XCTFail("No library to switch") }
    for (from, to) in [(mine, other), (other, mine), (mine, other), (other, mine)] {
      button(from).tap()
      let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", to)).firstMatch
      XCTAssertTrue(row.waitForExistence(timeout: 5))
      pause(0.5)
      mark("switch to \(to)")
      row.tap()
      XCTAssertTrue(button(to).waitForExistence(timeout: 15))
      XCTAssertTrue(gridBook().waitForExistence(timeout: 15))
      pause(1)
      attachScreen("source-\(to)")
    }
  }

  // MARK: Untouched

  /// What a page costs while nobody touches it.
  private func idle(_ page: String) {
    freshStart()
    tab(page).tap()
    pause(10)
    measure(metrics: [XCTCPUMetric(application: app), XCTMemoryMetric(application: app)], options: options(3)) { pause(5) }
  }

  func testIdleLibrary() { idle("Library") }
  func testIdleJournal() { idle("Journal") }
}
#endif
