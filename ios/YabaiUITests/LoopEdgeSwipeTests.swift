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
  }

  private func tap(_ item: XCUIElement) {
    XCTAssertTrue(item.wait(for: \.isHittable, toEqual: true, timeout: 15), "\(item)")
    item.tap()
  }

  private func swipeBack(_ height: CGFloat = 0.6) {
    let edge = app.coordinate(withNormalizedOffset: .init(dx: 0, dy: height))
    edge.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.8, dy: height)),
               withVelocity: .fast, thenHoldForDuration: 0)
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
    tap(button("loop-dock-search"))
    let field = app.textFields["library-search-field"].firstMatch
    tap(field)
    field.typeText("Lighthouse")
    tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Show all '")).firstMatch)
    XCTAssertTrue(button("Clear search").waitForExistence(timeout: 10))
    swipeBack()
    XCTAssertTrue(button("Clear search").waitForNonExistence(timeout: 5))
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
