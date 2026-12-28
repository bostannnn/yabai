#if targetEnvironment(simulator)
import UIKit
import XCTest

final class LoopLibraryPileTests: XCTestCase {
  override func setUpWithError() throws {
    try super.setUpWithError()
    continueAfterFailure = false
    let name = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? ""
    try XCTSkipUnless(name.hasPrefix("Loop QA "), "Requires a disposable Loop QA simulator")
  }

  @MainActor private func element(_ id: String) -> XCUIElement {
    app.descendants(matching: .any).matching(identifier: id).firstMatch
  }

  @MainActor private var pile: XCUIElement { element("library-pile") }
  @MainActor private var heading: XCUIElement { element("library-list-top") }
  @MainActor private var number: XCUIElement { element("library-in-progress") }
  @MainActor private var small: XCUIElement { element("library-continue") }
  @MainActor private var dock: XCUIElement { tab("Library") }

  @MainActor private func visible(_ item: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(item.wait(for: \.isHittable, toEqual: true, timeout: 15), item.identifier, file: file, line: line)
  }

  @MainActor private func tap(_ item: XCUIElement) {
    visible(item)
    item.tap()
  }

  /// The small book fades in over the source's name, and the test tool then says that nothing there can be tapped.
  /// A finger opens the book all the same, so this looks for the book and taps the place where it lies.
  @MainActor private func showsSmallBook(file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(small.waitForExistence(timeout: 15), "small book", file: file, line: line)
    XCTAssertLessThan(small.frame.midY, heading.frame.minY, file: file, line: line)
  }

  @MainActor private func pickView(_ id: String) {
    tap(button("library-view-heading"))
    let row = button(id)
    XCTAssertTrue(row.waitForExistence(timeout: 10))
    // Over the pile there is room for a part of the menu only.
    let menu = app.scrollViews.containing(.button, identifier: id).allElementsBoundByIndex
      .min { $0.frame.height < $1.frame.height }
    if let box = menu?.frame, row.frame.maxY > box.maxY {
      drag(app.coordinate(withNormalizedOffset: .zero).withOffset(.init(dx: box.midX, dy: box.maxY - 60)), y: -160)
    }
    tap(row)
  }

  @MainActor private func front(_ words: String) {
    let predicate = NSPredicate(format: "value CONTAINS %@", words)
    wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: pile)], timeout: 15)
  }

  @MainActor private func launch(local: Bool = false, large: Bool = false) {
    XCUIDevice.shared.orientation = .portrait
    let saved = app.launchEnvironment
    defer { app.launchEnvironment = saved }
    app.launchEnvironment = ["YABAI_VIEWS_ID": UUID().uuidString]
    let ready = XCTDarwinNotificationExpectation(notificationName: "com.example.unifiedreader.syntheticLibraryReady")
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                           "-YabaiSeedSyntheticLibrary", "48", "-YabaiLoopViews", "-YabaiSeedStartOnKavita"]
    if large { app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"] }
    app.launch()
    wait(for: [ready], timeout: 120)
    front("1 of ")
    if local { pickSource("Local", from: "Kavita") }
    front(local ? "Signal Flags" : "1 of ")
    XCTAssertTrue(heading.waitForExistence(timeout: 10))
  }

  @MainActor private func drag(_ point: XCUICoordinate, x: CGFloat = 0, y: CGFloat = 0, speed: CGFloat = 550) {
    point.press(forDuration: 0.05, thenDragTo: point.withOffset(.init(dx: x, dy: y)),
                withVelocity: .init(rawValue: speed), thenHoldForDuration: 0.2)
  }

  @MainActor private func fold() {
    let distance = pile.frame.height
    let start = app.coordinate(withNormalizedOffset: .init(dx: 0.45, dy: 0.77))
    // The simulator lets go with the speed of the drag, however long it holds. Slowly, the list stays at its stop.
    drag(start, y: -distance * 0.78, speed: 110)
    showsSmallBook()
  }

  @MainActor private func turn() {
    pile.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.28))
      .withOffset(.init(dx: min(150, pile.frame.width * 0.3), dy: 0)).tap()
    front("2 of ")
  }

  @MainActor func testTheFrontBookIsReadTurnedAndLookedAt() {
    launch(local: true)
    attachScreen("pile-rest")
    let rest = heading.frame.minY
    turn()
    front("Harbour Lights")
    let center = pile.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.28))
    center.press(forDuration: 0.8)
    tap(button("Book page"))
    tap(button("Close book page"))
    front("Harbour Lights")
    drag(center, x: -145)
    front("3 of ")
    XCTAssertEqual(heading.frame.minY, rest, accuracy: 1)
    attachScreen("pile-turned")
    center.tap()
    XCTAssertTrue(readerElement("pdf-reader-viewport").waitForExistence(timeout: 20))
    tapReaderControl("reader-back")
    front("1 of ")
  }

  @MainActor func testTheListComesUpAndTheFrontBookStaysInTheBar() {
    launch()
    let rest = heading.frame.minY
    fold()
    let top = heading.frame.minY
    XCTAssertLessThan(top, rest / 2)
    XCTAssertTrue(small.label.hasPrefix("Continue"))
    XCTAssertFalse(number.isHittable)
    attachScreen("pile-bar")
    app.swipeUp()
    visible(element("library-back-to-top"))
    XCTAssertEqual(heading.frame.minY, top, accuracy: 1)
    tap(element("library-back-to-top"))
    visible(number)
    XCTAssertEqual(heading.frame.minY, rest, accuracy: 1)
  }

  @MainActor func testADragOnTheBooksMovesTheList() {
    launch(local: true)
    let rest = heading.frame.minY
    drag(pile.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.56)), y: -pile.frame.height * 0.55)
    showsSmallBook()
    XCTAssertLessThan(heading.frame.minY, rest / 2)
    // The iOS scroll view begins below the bar.
    drag(app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.3)), y: rest * 0.65)
    front("Signal Flags")
    XCTAssertEqual(heading.frame.minY, rest, accuracy: 1)
  }

  @MainActor func testAPullOrASwipeOnTheFrontBookIsNeverATap() {
    launch(local: true)
    let rest = heading.frame.minY
    let center = pile.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.3))
    drag(center, y: 50)
    front("Signal Flags")
    drag(center, x: -140)
    front("Harbour Lights")
    XCTAssertEqual(heading.frame.minY, rest, accuracy: 1)
    drag(center, x: 140)
    front("Signal Flags")
    fold()
    small.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap()
    XCTAssertTrue(readerElement("comic-reader-viewport").waitForExistence(timeout: 20))
  }

  @MainActor func testTheDockMakesWayForTheListAndTheLastBookClearsIt() {
    launch()
    visible(dock)
    let top = dock.frame.minY
    fold()
    XCTAssertTrue(dock.wait(for: \.isHittable, toEqual: false, timeout: 5))
    app.swipeUp()
    drag(app.coordinate(withNormalizedOffset: .init(dx: 0.4, dy: 0.45)), y: 65)
    visible(dock)
    XCTAssertEqual(dock.frame.minY, top, accuracy: 1)
    let cards = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-'"))
    var last: CGFloat = 0
    for _ in 0..<8 {
      app.swipeUp()
      let foot = cards.allElementsBoundByIndex.map { $0.frame.maxY }.max() ?? 0
      if foot == last { break }
      last = foot
    }
    XCTAssertGreaterThan(last, heading.frame.maxY)
    XCTAssertLessThanOrEqual(last, min(top, element("library-back-to-top").frame.minY))
  }

  @MainActor func testFiltersOpenOverThePileAndAPickBringsTheListUp() {
    launch(local: true)
    let rest = heading.frame.minY
    tap(button("Filters"))
    tap(button("PDF"))
    tap(button("Close"))
    showsSmallBook()
    XCTAssertLessThan(heading.frame.minY, rest / 2)
    visible(gridBook("Channel Markers"))
  }

  @MainActor func testAFewBooksCanStillComeAllTheWayUp() {
    launch()
    pickView("library-view-library-kavita:library:night")
    showsSmallBook()
    let top = heading.frame.minY
    pickView("library-view-all")
    showsSmallBook()
    XCTAssertEqual(heading.frame.minY, top, accuracy: 1)
  }

  @MainActor private func finishFront() {
    pile.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.28)).press(forDuration: 0.8)
    tap(button("Mark finished"))
  }

  @MainActor private func leaveOneBook() {
    finishFront()
    front("Harbour Lights")
    finishFront()
    front("Channel Markers")
  }

  @MainActor func testOneBookHasNoNumberAndNothingToTurn() {
    launch(local: true)
    leaveOneBook()
    XCTAssertTrue(number.waitForNonExistence(timeout: 10))
    drag(pile.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.3)), x: -145)
    front("Channel Markers")
    XCTAssertFalse((pile.value as? String ?? "").contains("1 of 1"))
    attachScreen("pile-one-book")
  }

  @MainActor func testNothingInProgressIsAShortHeader() {
    launch(local: true)
    let full = heading.frame.minY
    leaveOneBook()
    finishFront()
    XCTAssertTrue(pile.wait(for: \.label, toEqual: "Nothing in progress. Open anything below to start", timeout: 15))
    XCTAssertLessThan(heading.frame.minY, full * 0.7)
    attachScreen("pile-nothing")
    // VoiceOver needs a place to point at.
    XCTAssertGreaterThan(pile.frame.height, 40)
    XCTAssertGreaterThan(pile.frame.width, 200)
    drag(app.coordinate(withNormalizedOffset: .init(dx: 0.45, dy: 0.6)), y: -220)
    XCTAssertLessThan(heading.frame.minY, full * 0.35)
  }

  @MainActor func testSeriesHasItsOwnPileAndBackInPlaceOfTheSource() {
    launch()
    pickView("library-view-library-kavita:library:night")
    tap(element("library-grid-card-kavita:series:kavita:library:night::6"))
    visible(button("Back to source library"))
    visible(pile)
    visible(heading)
    XCTAssertFalse(number.exists)
    fold()
    showsSmallBook()
    tap(button("Back to source library"))
    visible(button("library-view-heading"))
  }

  @MainActor func testResultsAndPickingBringTheListUp() {
    launch()
    let rest = heading.frame.minY
    tap(button("More options"))
    tap(button("Select books"))
    visible(button("Select all"))
    let up = heading.frame.minY
    XCTAssertLessThan(up, rest / 2)
    drag(app.coordinate(withNormalizedOffset: .init(dx: 0.4, dy: 0.4)), y: 280)
    XCTAssertEqual(heading.frame.minY, up, accuracy: 1)
    XCTAssertFalse(small.exists)
    attachScreen("pile-selecting")
    tap(button("Cancel selection"))
    visible(number)
    XCTAssertEqual(heading.frame.minY, rest, accuracy: 1)
    tap(button("library-search"))
    let field = app.textFields["library-search-field"].firstMatch
    tap(field)
    field.typeText("Lighthouse")
    // Return opens the first book found.
    tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Show all '")).firstMatch)
    visible(button("library-applied-search"))
    XCTAssertEqual(heading.frame.minY, up, accuracy: 1)
    XCTAssertFalse(small.exists)
    attachScreen("pile-search")
    tap(button("Clear search"))
    visible(number)
    XCTAssertEqual(heading.frame.minY, rest, accuracy: 1)
  }

  /// Search lies over the page. Cancel finds the page as it was, also with the keyboard still up.
  @MainActor func testCancelKeepsThePlace() {
    launch()
    app.swipeUp()
    RunLoop.current.run(until: Date().addingTimeInterval(1))
    let cards = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-'"))
    let card = cards.allElementsBoundByIndex.first { $0.frame.minY > heading.frame.maxY && $0.isHittable }!
    let id = card.identifier, top = card.frame.minY
    let field = app.textFields["library-search-field"].firstMatch
    for typed in [false, true] {
      tap(button("library-search"))
      visible(field)
      if typed { field.typeText("s") }
      attachScreen(typed ? "place-results" : "place-recent")
      tap(button("search-cancel"))
      XCTAssertTrue(field.waitForNonExistence(timeout: 5))
      RunLoop.current.run(until: Date().addingTimeInterval(1))
      attachScreen(typed ? "place-after-results" : "place-after")
      XCTAssertEqual(element(id).frame.minY, top, accuracy: 2)
    }
  }

  /// A series' page has the same buttons, and only its issues are searched.
  @MainActor func testSearchInASeries() {
    launch()
    pickView("library-view-library-kavita:library:night")
    tap(element("library-grid-card-kavita:series:kavita:library:night::6"))
    visible(button("Back to source library"))
    tap(button("library-search"))
    let field = app.textFields["library-search-field"].firstMatch
    visible(field)
    RunLoop.current.run(until: Date().addingTimeInterval(1))
    attachScreen("series-issues")
    field.typeText("2")
    XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS '2'")).firstMatch.waitForExistence(timeout: 10))
    RunLoop.current.run(until: Date().addingTimeInterval(1))
    attachScreen("series-found")
    tap(button("search-cancel"))
    visible(button("Back to source library"))
  }

  @MainActor func testTheNumberShowsTheBooksInProgress() {
    launch()
    XCTAssertEqual(number.value as? String, "8")
    XCTAssertFalse(number.isSelected)
    tap(number)
    showsSmallBook()
    XCTAssertEqual(button("library-view-heading").label, "In progress")
    attachScreen("pile-in-progress")
    tap(dock)
    visible(number)
    XCTAssertTrue(number.isSelected)
    tap(number)
    XCTAssertTrue(button("library-view-heading").wait(for: \.label, toEqual: "All titles", timeout: 10))
  }

  @MainActor private func sort(_ from: String, _ to: String) {
    tap(button("Sort by " + from))
    tap(button(to))
    if button("Done").exists { tap(button("Done")) }
    visible(button("Sort by " + to))
  }

  @MainActor func testAnotherOrderLeavesTheHeaderAlone() {
    launch()
    let rest = heading.frame.minY
    sort("Last read", "Title")
    XCTAssertEqual(heading.frame.minY, rest, accuracy: 1)
    fold()
    let up = heading.frame.minY
    sort("Title", "Last read")
    XCTAssertEqual(heading.frame.minY, up, accuracy: 1)
  }

  @MainActor func testALetterLandsBelowTheHeading() throws {
    launch()
    sort("Last read", "Title")
    let rail = app.descendants(matching: .any)["Jump to a letter"].firstMatch
    XCTAssertFalse(rail.isHittable)
    fold()
    visible(rail)
    XCTAssertGreaterThanOrEqual(rail.frame.minY, heading.frame.maxY - 1)
    let before = gridBook().identifier
    rail.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.55)).tap()
    visible(element("library-back-to-top"))
    let cards = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-'"))
    let tile = try XCTUnwrap(cards.allElementsBoundByIndex.first { $0.frame.midY > heading.frame.maxY })
    XCTAssertNotEqual(tile.identifier, before)
    XCTAssertGreaterThanOrEqual(tile.frame.minY, heading.frame.maxY)
    attachScreen("pile-letter")
  }

  @MainActor func testVoiceOverFindsOneBookThatCanBeTurned() {
    launch(local: true)
    XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "library-pile").count, 1)
    XCTAssertEqual(pile.label, "In progress")
    front("1 of ")
    front("%")
    turn()
    front("Harbour Lights")
  }

  @MainActor func testLargeTextKeepsEveryWord() {
    launch(large: true)
    visible(number)
    XCTAssertLessThanOrEqual(button("Kavita").frame.maxX, number.frame.minX)
    XCTAssertEqual(button("Kavita").frame.midY, number.frame.midY, accuracy: 2)
    attachScreen("pile-large")
  }

  @MainActor func testTabletFiltersReplaceThePaneAndReturnItsBook() throws {
    try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad)
    launch()
    turn()
    XCUIDevice.shared.orientation = .landscapeLeft
    defer { XCUIDevice.shared.orientation = .portrait }
    visible(button("Hide shelves"))
    front("2 of ")
    XCTAssertLessThanOrEqual(pile.frame.maxX, heading.frame.minX + 1)
    tap(button("Filters"))
    tap(button("Close filters"))
    front("2 of ")
    tap(button("Hide shelves"))
    showsSmallBook()
    tap(button("Show shelves"))
    front("2 of ")
    attachScreen("pile-pane")
  }
}
#endif
