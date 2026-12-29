#if targetEnvironment(simulator)
import XCTest

/// A swipe from the left edge does what Back does, also where no page was pushed: in a selection, on a book opened from
/// another book's page, and on the page that adds a source. Needs no server. Run on a "Loop QA …" simulator.
@MainActor
final class LoopEdgeSwipeTests: XCTestCase {
  override func setUpWithError() throws {
    try super.setUpWithError()
    continueAfterFailure = false
    let name = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? ""
    try XCTSkipUnless(name.hasPrefix("Loop QA "), "Requires a disposable simulator")
  }

  private func launch() {
    XCUIDevice.shared.orientation = .portrait
    let ready = XCTDarwinNotificationExpectation(notificationName: "com.example.unifiedreader.syntheticLibraryReady")
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                           "-YabaiSeedSyntheticLibrary", "48", "-YabaiLoopViews", "-YabaiSeedStartOnKavita"]
    app.launch()
    wait(for: [ready], timeout: 120)
    // The books come a moment after the seed. Before that the test tool can call a button on the page untouchable for good.
    let pile = app.descendants(matching: .any).matching(identifier: "library-pile").firstMatch
    wait(for: [XCTNSPredicateExpectation(predicate: .init(format: "value CONTAINS '1 of '"), object: pile)], timeout: 15)
    // The page is still settling then. A button asked about in that second stays untouchable for the tool.
    RunLoop.current.run(until: Date().addingTimeInterval(1))
  }

  private func tap(_ item: XCUIElement) {
    XCTAssertTrue(item.wait(for: \.isHittable, toEqual: true, timeout: 15), "\(item)")
    item.tap()
  }

  func testLeavesASelection() {
    launch()
    tap(button("More options"))
    tap(button("Select books"))
    XCTAssertTrue(button("Cancel selection").waitForExistence(timeout: 10))
    swipeBack()
    XCTAssertTrue(button("Cancel selection").waitForNonExistence(timeout: 5))
    XCTAssertTrue(button("More options").waitForExistence(timeout: 5))
  }

  func testLeavesTheResultsOfASearch() {
    launch()
    tap(button("library-search"))
    let field = app.textFields["library-search-field"].firstMatch
    tap(field)
    field.typeText("Lighthouse")
    tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Show all '")).firstMatch)
    let applied = button("library-applied-search")
    XCTAssertTrue(applied.waitForExistence(timeout: 10))
    swipeBack()
    XCTAssertTrue(applied.waitForNonExistence(timeout: 5))
  }

  func testReturnsFromARelatedBook() {
    launch()
    let card = gridBook("The Lighthouse")
    XCTAssertTrue(card.waitForExistence(timeout: 15))
    card.press(forDuration: 1.2)
    tap(button("Book page"))
    XCTAssertTrue(button("Close book page").waitForExistence(timeout: 10))
    let related = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'A Natural History'")).firstMatch
    for _ in 0..<6 where !(related.exists && related.isHittable) { app.swipeUp() }
    tap(related)
    XCTAssertTrue(button("Previous book").waitForExistence(timeout: 10))
    swipeBack(0.3)
    XCTAssertTrue(button("Previous book").waitForNonExistence(timeout: 5))
    XCTAssertTrue(button("Close book page").exists)
  }

  func testLeavesThePageThatAddsASource() {
    launch()
    tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Kavita'")).firstMatch)
    tap(button("Add a server"))
    XCTAssertTrue(app.staticTexts["Add a source"].firstMatch.waitForExistence(timeout: 15))
    swipeBack()
    XCTAssertTrue(app.staticTexts["Add a source"].firstMatch.waitForNonExistence(timeout: 5))
  }
}
#endif
