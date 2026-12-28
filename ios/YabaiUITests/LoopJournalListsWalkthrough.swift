#if targetEnvironment(simulator)
import UIKit
import XCTest

/// Offline catalog only. Run on a fresh disposable simulator with parallel testing disabled.
final class LoopJournalListsWalkthrough: XCTestCase {
  override func setUpWithError() throws {
    try super.setUpWithError()
    continueAfterFailure = false
    let name = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? ""
    try XCTSkipUnless(name.hasPrefix("Loop JL ") || name.hasPrefix("Loop QA "), "Requires a disposable Loop simulator")
  }

  @MainActor private func start(_ tab: String) {
    XCUIDevice.shared.orientation = .portrait
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-YabaiSeedSyntheticLibrary", "48"]
    app.launch()
    openTabAfterLaunch(tab.capitalized)
  }

  @MainActor private func named(_ name: String) -> XCUIElement {
    app.descendants(matching: .any).matching(
      NSPredicate(format: "label == %@ OR label BEGINSWITH %@", name, name + ",")
    ).firstMatch
  }

  @MainActor private func open(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
    let item = named(name)
    XCTAssertTrue(item.waitForExistence(timeout: 12), name, file: file, line: line)
    item.tap()
  }

  @MainActor private func capture(_ scene: String, showing name: String,
                                  file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(named(name).waitForExistence(timeout: 12), name, file: file, line: line)
    // Buttons become accessible before the navigation slide is complete.
    RunLoop.current.run(until: Date().addingTimeInterval(0.65))
    attachScreen(scene)
  }

  @MainActor private func captureBreakdown(_ scene: String) {
    let total = app.staticTexts["journal-breakdown-total"].firstMatch
    XCTAssertTrue(total.waitForExistence(timeout: 12), "The chart sheet must show more than its header")
    XCTAssertFalse(total.label.isEmpty)
    capture(scene, showing: "Close")
    backOrClose()
  }

  @MainActor private func dragUp(from element: XCUIElement, x: CGFloat = 0.5) {
    XCTAssertTrue(element.wait(for: \.isHittable, toEqual: true, timeout: 10))
    let start = element.coordinate(withNormalizedOffset: .init(dx: x, dy: 0.5))
    start.press(forDuration: 0.08, thenDragTo: start.withOffset(.init(dx: 0, dy: -140)),
                withVelocity: .slow, thenHoldForDuration: 0.2)
  }

  /// Only the generated local comic is rated. No server, upload, or account is involved.
  @MainActor func testZZJournalRatings() throws {
    let name = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? ""
    try XCTSkipUnless(name.hasPrefix("Loop QA Catalog "), "Requires the disposable Local comic")
    start("journal")
    open("Month")
    if named("Details, Pages per day").exists {
      open("Details, Pages per day")
      captureBreakdown("daily")
    }
    open("See all, Finished")
    capture("finished", showing: "Signal Flags")
    open("Signal Flags")
    let stars = app.descendants(matching: .any)["journal-rating-stars"].firstMatch
    XCTAssertTrue(stars.waitForExistence(timeout: 10))
    func point(_ x: CGFloat) -> XCUICoordinate {
      stars.coordinate(withNormalizedOffset: .init(dx: x, dy: 0.5))
    }
    func expectRating(_ value: String) {
      XCTAssertTrue(stars.wait(for: \.label, toEqual: "Rating, Rated \(value). Tap again to clear", timeout: 10), stars.label)
    }
    if !stars.label.contains("Rated 3.5") { point(0.65).tap() }
    expectRating("3.5")
    XCTAssertTrue(button("Clear rating").wait(for: \.isEnabled, toEqual: true, timeout: 10))
    capture("review", showing: "Your rating")
    point(0.25).press(forDuration: 0.08, thenDragTo: point(0.95),
                      withVelocity: .slow, thenHoldForDuration: 0.2)
    expectRating("5.0")
    point(0.14).press(forDuration: 0.5)
    expectRating("1.0")
    let before = stars.label
    dragUp(from: stars, x: 0.5)
    XCTAssertEqual(stars.label, before, "Scrolling from the stars must leave the saved rating unchanged")
    open("Close")
    open("See all, Finished")
    capture("finishedRated", showing: "Signal Flags")
    open("Waiting for a rating")
    capture("unrated", showing: "Channel Markers")
    open("Close")
    open("Year")
    open("See all, Ratings")
    capture("ratings", showing: "Signal Flags")
    open("Close")
    open("Titles by rating")
    capture("stacks", showing: "Signal Flags")
    open("Close")
  }

  @MainActor func testJournalOverview() {
    start("journal")
    if named("Your first page awaits").waitForExistence(timeout: 3) {
      attachScreen("newlog")
    } else {
      open("Month")
      XCTAssertTrue(named("Previous period").waitForExistence(timeout: 12))
      attachScreen("journal-start")
      if named("Details, By hour").exists {
        open("Details, By hour")
        captureBreakdown("hours")
        let chart = app.descendants(matching: .any)["journal-hour-chart"].firstMatch
        XCTAssertTrue(chart.wait(for: \.isHittable, toEqual: true, timeout: 10))
        let initialY = chart.frame.midY
        dragUp(from: chart)
        XCTAssertLessThan(chart.frame.midY, initialY - 30, "The Journal should scroll from the hour bars")
        app.swipeDown()
      }
      if button("Previous period").isEnabled {
        open("Previous period")
        attachScreen("previous")
        open("Next period")
      }
      let activeDay = app.buttons.matching(NSPredicate(format: "label ENDSWITH ' finished'")).firstMatch
      if activeDay.waitForExistence(timeout: 3) {
        activeDay.tap()
        capture("day", showing: "Close")
        backOrClose()
      }
      if named("All categories").exists {
        open("All categories")
        capture("taste", showing: "Most read")
        backOrClose()
      }
      if named("Reading time").exists {
        open("Year")
        if named("Details, Reading time by month").waitForExistence(timeout: 4) {
          open("Details, Reading time by month")
          captureBreakdown("monthly")
        }
        open("Month")
      }
    }
  }

  @MainActor func testListActions() {
    start("lists")
    let folder = named("Want to read")
    XCTAssertTrue(folder.wait(for: \.isHittable, toEqual: true, timeout: 12))
    folder.press(forDuration: 0.8)
    capture("manage", showing: "Select several")
    // Between the menu and the dock.
    app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.85)).tap()
    XCTAssertTrue(named("Select several").waitForNonExistence(timeout: 10))
    XCTAssertTrue(folder.wait(for: \.isHittable, toEqual: true, timeout: 10))
    folder.tap()
    capture("want", showing: "More for this list")
  }

  @MainActor func testManualList() throws {
    let name = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? ""
    try XCTSkipUnless(name.hasPrefix("Loop QA Catalog "), "Requires a temporary catalog")
    start("lists")
    open("New list")
    open("List")
    let field = app.textFields.firstMatch
    XCTAssertTrue(field.waitForExistence(timeout: 10))
    field.tap()
    field.typeText("Weekend reading")
    open("Create list")
    if !named("More for this list").waitForExistence(timeout: 4) {
      open("Weekend reading")
    }
    capture("blanklist", showing: "Add books")
    XCTAssertFalse(named("Select books").exists)
    open("More for this list")
    XCTAssertTrue(named("Delete list").waitForExistence(timeout: 12))
    XCTAssertFalse(named("Select books").exists)
    open("Delete list")
    capture("deleteList", showing: "Cancel")
    open("Cancel")
    open("Add books")
    capture("add", showing: "Done")
  }

  /// Create and edit only this local test list, using the real generated files.
  @MainActor func testZZManualBookOrder() throws {
    let name = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? ""
    try XCTSkipUnless(name.hasPrefix("Loop QA Catalog "), "Requires the disposable Local catalog")
    start("lists")
    let title = "Winter reading"
    // The All tab only shows one row. On a rerun this list may be beyond that row.
    let place = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Your lists,'")).firstMatch
    XCTAssertTrue(place.waitForExistence(timeout: 12))
    place.tap()
    if named(title).waitForExistence(timeout: 3) {
      open(title)
    } else {
      open("New list")
      open("List")
      let field = app.textFields["Name"].firstMatch
      XCTAssertTrue(field.wait(for: \.isHittable, toEqual: true, timeout: 12))
      field.tap()
      field.typeText(title)
      open("Create list")
      if !named("More for this list").waitForExistence(timeout: 5) { open(title) }
    }
    if !named("Select books").waitForExistence(timeout: 3) {
      open("Add books")
      XCTAssertTrue(button("Done").waitForExistence(timeout: 10))
      let covers = app.descendants(matching: .any)
        .matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-'"))
      XCTAssertTrue(covers.firstMatch.waitForExistence(timeout: 10))
      let visible = covers.allElementsBoundByIndex.filter { $0.isHittable }
      XCTAssertEqual(visible.count, 3, "The disposable Local catalog has exactly three files")
      for cover in visible { cover.tap() }
      capture("adding", showing: "3 picked")
      open("Done")
    }
    capture("manual", showing: "Select books")
    open("Select books")
    open("Channel Markers")
    open("Harbour Lights")
    capture("listpick", showing: "2 selected")
    XCTAssertLessThan(named("2 selected").frame.maxY, button("Channel Markers").frame.minY)
    for action in ["Select all", "Move to the top", "Remove"] {
      XCTAssertTrue(button(action).exists, action)
    }
    open("Stop selecting")
    open("More for this list")
    open("Edit")
    capture("edit", showing: "Reading order")
    XCTAssertGreaterThan(button("Done").frame.minY, named("Reading order").frame.maxY)
    open("Harbour Lights")
    capture("move", showing: "Remove from list")
    open("Close")
    open("Cancel")
  }

  @MainActor func testListsVisibility() {
    start("lists")
    capture("overview", showing: "Want to read")
    open("More options")
    open("What Lists shows")
    capture("visible", showing: "Close")
    open("Close")
    open("More options")
    open("Select several")
    open("Select all")
    capture("several", showing: "Pin")
    open("Close")
    open("Want to read")
    capture("want", showing: "Add books")
    open("Date added")
    capture("listSort", showing: "List order")
    open("Done")
  }

  @MainActor func testPlace() {
    start("lists")
    // The overview also has a section heading with the same label and count.
    let place = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Your lists,'")).firstMatch
    XCTAssertTrue(place.waitForExistence(timeout: 12))
    place.tap()
    capture("device", showing: "Back to all lists")
    app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sort by '")).firstMatch.tap()
    capture("placeSort", showing: "Sort lists")
    open("Close")
    open("Back to all lists")
  }

  /// The field stays at the top. The results take the folders' place, start under it and end above the keyboard.
  @MainActor func testListSearch() {
    start("lists")
    let field = app.textFields["search-field"].firstMatch
    XCTAssertTrue(field.wait(for: \.isHittable, toEqual: true, timeout: 12))
    // From anywhere in the folders.
    app.swipeUp()
    let places = named("Your lists")
    XCTAssertTrue(places.isHittable)
    field.tap()
    let cancel = button("search-cancel")
    XCTAssertTrue(cancel.wait(for: \.isHittable, toEqual: true, timeout: 10))
    XCTAssertTrue(places.waitForNonExistence(timeout: 5), "The places step aside")
    capture("lists-search-open", showing: "Cancel")
    field.typeText("wan")
    let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Want to read, '")).firstMatch
    XCTAssertTrue(row.wait(for: \.isHittable, toEqual: true, timeout: 10))
    capture("lists-search-found", showing: "Lists")
    XCTAssertLessThan(row.frame.minY - field.frame.maxY, 80, "The results start at the top")
    app.swipeUp()
    XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "A drag on the results puts the keyboard away")
    row.tap()
    XCTAssertTrue(button("Back").waitForExistence(timeout: 12), "A found list opens on its own page")
    attachScreen("lists-search-opened")
    open("Back")
    XCTAssertTrue(field.wait(for: \.isHittable, toEqual: true, timeout: 10))
    XCTAssertEqual(field.value as? String, "wan", "Back returns to the results")
    field.tap()
    field.typeText("\n")
    XCTAssertTrue(button("Back").waitForExistence(timeout: 12), "The keyboard's Search key opens the first result")
    XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
    open("Back")
    XCTAssertTrue(row.wait(for: \.isHittable, toEqual: true, timeout: 10))
    row.press(forDuration: 1)
    app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Select'")).firstMatch.tap()
    capture("lists-search-picking", showing: "1 selected")
    open("Close")
    XCTAssertTrue(cancel.wait(for: \.isHittable, toEqual: true, timeout: 10))
    cancel.tap()
    XCTAssertTrue(places.wait(for: \.isHittable, toEqual: true, timeout: 10))
    capture("lists-search-cancelled", showing: "Your lists")
  }

  /// What no list holds may still be in the library: the same words go on there.
  @MainActor func testSearchGoesOnInTheLibrary() {
    start("lists")
    let field = app.textFields["search-field"].firstMatch
    XCTAssertTrue(field.wait(for: \.isHittable, toEqual: true, timeout: 12))
    field.tap()
    field.typeText("líght")
    capture("lists-search-elsewhere", showing: "Cancel")
    button("lists-search-library").tap()
    let library = app.textFields["library-search-field"].firstMatch
    XCTAssertTrue(library.waitForExistence(timeout: 12))
    XCTAssertEqual(library.value as? String, "líght")
    capture("library-search-from-lists", showing: "Books")
    button("search-cancel").tap()
    XCTAssertTrue(button("library-search").wait(for: \.isHittable, toEqual: true, timeout: 10))
    openTabAfterLaunch("Lists")
    XCTAssertTrue(named("Your lists").wait(for: \.isHittable, toEqual: true, timeout: 10), "Another tab ends the search")
  }

  /// The cards lie on each other at the top, like the folders on Lists.
  @MainActor func testJournalPile() throws {
    // Only a library seeded on a "Loop QA Catalog" simulator has reading in its Journal.
    app.launchEnvironment = ["YABAI_JOURNAL_ID": UUID().uuidString]
    defer { app.launchEnvironment = [:] }
    start("journal")
    try XCTSkipIf(named("Your first page awaits").waitForExistence(timeout: 3), "This library has no reading")
    open("Year")
    XCTAssertTrue(named("Previous period").waitForExistence(timeout: 12))
    RunLoop.current.run(until: Date().addingTimeInterval(1))
    attachScreen("pile-0")
    let window = app.windows.firstMatch
    let from = window.coordinate(withNormalizedOffset: .init(dx: 0.03, dy: 0.72))
    for step in 1...9 {
      from.press(forDuration: 0.05, thenDragTo: from.withOffset(.init(dx: 0, dy: -210)), withVelocity: .default, thenHoldForDuration: 0.2)
      attachScreen("pile-\(step)")
    }
    XCTAssertTrue(named("Previous period").isHittable, "The period stays above the pile")
    let more = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Details, ' OR label BEGINSWITH 'See all, '"))
      .allElementsBoundByIndex.last(where: \.isHittable)
    more?.tap()
    if more != nil { capture("pile-opened", showing: "Close"); backOrClose() }
    open("Month")
    RunLoop.current.run(until: Date().addingTimeInterval(1))
    attachScreen("pile-month")
    for _ in 1...4 { app.swipeUp(velocity: .fast) }
    attachScreen("pile-month-end")
    open("Year")
    RunLoop.current.run(until: Date().addingTimeInterval(1))
    attachScreen("pile-year-again")
    app.swipeDown(velocity: .fast)
    app.swipeDown(velocity: .fast)
    app.swipeDown(velocity: .fast)
    attachScreen("pile-back")
    XCTAssertTrue(named("Previous period").wait(for: \.isHittable, toEqual: true, timeout: 10))
  }

  /// The page of lists ends with the last folder in front of the others.
  @MainActor func testListsEnd() {
    start("lists")
    XCTAssertTrue(app.textFields["Search lists and books"].firstMatch.waitForExistence(timeout: 12))
    attachScreen("lists-top")
    for _ in 1...4 { app.swipeUp(velocity: .fast) }
    RunLoop.current.run(until: Date().addingTimeInterval(1))
    attachScreen("lists-end")
    XCTAssertTrue(app.textFields["Search lists and books"].firstMatch.isHittable, "Search stays above the folders")
    app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Your lists,'")).firstMatch.tap()
    app.swipeUp(velocity: .fast)
    attachScreen("lists-place")
    XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sort by '")).firstMatch.isHittable, "Sort stays above the folders")
  }

  @MainActor private func pickGenre(_ title: String) {
    let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title + ", ")).firstMatch
    XCTAssertTrue(row.wait(for: \.isHittable, toEqual: true, timeout: 12))
    XCTAssertEqual(row.value as? String, "Unchecked")
    row.tap()
    XCTAssertTrue(row.wait(for: \.isSelected, toEqual: true, timeout: 10))
    XCTAssertEqual(row.value as? String, "Checked")
  }

  @MainActor func testSmartListDraft() {
    start("lists")
    open("New list")
    open("Smart list")
    open("Build with rules")
    let name = app.textFields["Name"].firstMatch
    XCTAssertTrue(name.wait(for: \.isHittable, toEqual: true, timeout: 12))
    name.tap()
    name.typeText("Mystery picks\n")
    capture("smartDraft", showing: "Add rule")
    open("Limit")
    capture("smartLimit", showing: "10")
    closeSheet()
    open("Sort by")
    capture("smartOrder", showing: "Published")
    closeSheet()
    open("Add rule")
    capture("changeRule", showing: "Genre")
    open("Genre")
    pickGenre("Mystery")
    capture("rule", showing: "Save rule")
    open("Save rule")
    capture("smart", showing: "Add group")
    open("Add group")
    open("Genre")
    pickGenre("Adventure")
    open("Save rule")
    capture("group", showing: "And this group")
  }

  /// Collect real reading time on the generated local comic. Never seed journal entries.
  @MainActor func testZReadingSession() throws {
    let name = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? ""
    try XCTSkipUnless(name.hasPrefix("Loop QA Catalog "), "Requires the disposable Local comic")
    start("library")
    foldLibraryList()
    let cover = readerElement("library-grid-card-comic-bceb809c")
    XCTAssertTrue(cover.waitForExistence(timeout: 10))
    cover.tap()
    XCTAssertTrue(readerElement("comic-reader-viewport").waitForExistence(timeout: 30))
    setReaderBars(visible: true)
    let slider = readerElement("reader-page-slider")
    XCTAssertTrue(slider.waitForExistence(timeout: 10))
    slider.coordinate(withNormalizedOffset: .init(dx: 0.1, dy: 0.5))
      .press(forDuration: 0.15, thenDragTo: slider.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: 0.5)))
    RunLoop.current.run(until: Date().addingTimeInterval(6))
    setReaderBars(visible: true)
    tapReaderControl("reader-back")
    let journal = tab("Journal")
    XCTAssertTrue(journal.waitForExistence(timeout: 20))
    journal.tap()
    open("Month")
    capture("sparse", showing: "Reading time")
    open("Details, By hour")
    captureBreakdown("hours")
    if named("All categories").exists {
      open("All categories")
      capture("taste", showing: "Most read")
      backOrClose()
    }
    open("See all What you read")
    capture("readtime", showing: "Signal Flags")
    open("Signal Flags")
    capture("history", showing: "Your rating")
    open("Remove from journal")
    capture("resetlog", showing: "Cancel")
    open("Cancel")
  }
}

extension LoopJournalListsWalkthrough {
  @MainActor private func requireLocalCatalog() throws {
    let env = ProcessInfo.processInfo.environment
    try XCTSkipUnless(env["SIMULATOR_DEVICE_NAME"]?.hasPrefix("Loop QA Catalog ") == true
      && env["LOOP_FILE_FAULTS"] == "1", "Requires the disposable recovery fixtures and Winter reading")
  }

  @MainActor private func openWinterComic() {
    start("lists")
    let place = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Your lists,'")).firstMatch
    XCTAssertTrue(place.waitForExistence(timeout: 12))
    place.tap()
    if !named("Winter reading").waitForExistence(timeout: 2), named("Read through").exists { open("Read through") }
    open("Winter reading")
    open("Signal Flags")
    XCTAssertTrue(readerElement("comic-reader-viewport").waitForExistence(timeout: 30))
  }

  @MainActor private func moveComicSlider(to position: CGFloat) {
    setReaderBars(visible: true)
    let slider = readerElement("reader-page-slider")
    XCTAssertTrue(slider.waitForExistence(timeout: 10))
    slider.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: 0.5))
      .press(forDuration: 0.15, thenDragTo: slider.coordinate(withNormalizedOffset: .init(dx: position, dy: 0.5)))
  }

  @MainActor func testZZWalkDailyPages() throws {
    try startIsolatedCatalog()
    foldLibraryList()
    let comic = app.descendants(matching: .any).matching(
      NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-' AND label BEGINSWITH 'Signal Flags'")
    ).firstMatch
    XCTAssertTrue(comic.waitForExistence(timeout: 12))
    comic.tap()
    XCTAssertTrue(readerElement("comic-reader-viewport").waitForExistence(timeout: 30))
    moveComicSlider(to: 0.35)
    for _ in 0..<3 {
      tapAt(0.90, 0.5, "advance")
      RunLoop.current.run(until: Date().addingTimeInterval(1))
    }
    RunLoop.current.run(until: Date().addingTimeInterval(6))
    setReaderBars(visible: true)
    tapReaderControl("reader-back")
    let journal = tab("Journal")
    XCTAssertTrue(journal.waitForExistence(timeout: 20))
    journal.tap()
    open("Month")
    let pages = named("Details, Pages per day")
    for _ in 0..<4 where !pages.exists || !pages.isHittable { app.swipeUp() }
    open("Details, Pages per day")
    captureBreakdown("daily")
  }

  @MainActor private func startIsolatedCatalog() throws {
    try requireLocalCatalog()
    let ready = XCTDarwinNotificationExpectation(notificationName: "com.example.unifiedreader.syntheticLibraryReady")
    app.launchEnvironment = ["YABAI_JOURNAL_ID": UUID().uuidString]
    defer { app.launchEnvironment = [:] }
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-YabaiSeedSyntheticLibrary", "16"]
    app.launch()
    wait(for: [ready], timeout: 45)
    XCTAssertTrue(tab("Library").waitForExistence(timeout: 20))
  }

  @MainActor func testZZWalkJournalPeriods() throws {
    try startIsolatedCatalog()
    let journal = tab("Journal")
    XCTAssertTrue(journal.waitForExistence(timeout: 20))
    journal.tap()
    open("Year")
    let previous = button("Previous period")
    XCTAssertTrue(previous.wait(for: \.isEnabled, toEqual: true, timeout: 10))
    previous.tap()
    let empty = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'No reading in'")).firstMatch
    XCTAssertTrue(empty.waitForExistence(timeout: 10))
    capture("quiet", showing: empty.label)
    app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Go to '")).firstMatch.tap()
    open("Month")
    let pages = named("Details, Pages per day")
    for _ in 0..<4 where !pages.exists || !pages.isHittable { app.swipeUp() }
    open("Details, Pages per day")
    captureBreakdown("daily")
  }

  @MainActor func testZZWalkEmptySmartList() throws {
    try requireLocalCatalog()
    start("lists")
    open("New list")
    open("Smart list")
    open("Build with rules")
    let field = app.textFields["Name"].firstMatch
    XCTAssertTrue(field.wait(for: \.isHittable, toEqual: true, timeout: 12))
    field.tap()
    field.typeText("Mystery picks\n")
    for negate in [false, true] {
      open("Add rule")
      open("Genre")
      if negate { open("None of") }
      open("Mystery")
      open("Save rule")
      XCTAssertTrue(button("Save rule").waitForNonExistence(timeout: 10))
    }
    let empty = named("No matching books")
    XCTAssertTrue(empty.waitForExistence(timeout: 12))
    let save = named("Save list")
    XCTAssertLessThanOrEqual(empty.frame.maxY, save.frame.minY)
    capture("zero", showing: "No matching books")
  }

  @MainActor func testZZWalkFinishWinterList() throws {
    try requireLocalCatalog()
    openWinterComic()
    moveComicSlider(to: 0.998)
    XCTAssertFalse(named("Your rating").waitForExistence(timeout: 3) || named("Done").exists)
    tapAt(0.9, 0.5, "advance")
    if button("Done").waitForExistence(timeout: 8) {
      capture("listend", showing: "Winter reading")
      open("Done")
    }
    capture("completedComic", showing: "Your rating")
    if named("Read next").exists { capture("orderend", showing: "Read next") }
    open("Back to the list")
    let journal = tab("Journal")
    XCTAssertTrue(journal.waitForExistence(timeout: 20))
    journal.tap()
    open("Month")
    let row = named("Winter reading")
    for _ in 0..<6 where !row.isHittable { app.swipeUp() }
    open("Winter reading")
    capture("listwin", showing: "List finished")
  }

  @MainActor func testZZWalkNextInList() throws {
    try startIsolatedCatalog()
    tab("Lists").tap()
    open("New list")
    open("List")
    let field = app.textFields["Name"].firstMatch
    XCTAssertTrue(field.wait(for: \.isHittable, toEqual: true, timeout: 12))
    field.tap()
    field.typeText("Winter reading")
    open("Create list")
    if !named("More for this list").waitForExistence(timeout: 5) { open("Winter reading") }
    open("Add books")
    let all = app.descendants(matching: .any)
    for title in ["Signal Flags", "Channel Markers", "Harbour Lights"] {
      let cover = all.matching(
        NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-' AND label BEGINSWITH %@", title)
      ).firstMatch
      XCTAssertTrue(cover.waitForExistence(timeout: 12), title)
      cover.tap()
    }
    open("Done")
    open("Signal Flags")
    XCTAssertTrue(readerElement("comic-reader-viewport").waitForExistence(timeout: 30))
    moveComicSlider(to: 0.998)
    XCTAssertFalse(named("Your rating").waitForExistence(timeout: 3))
    tapAt(0.9, 0.5, "advance")
    XCTAssertTrue(named("Your rating").waitForExistence(timeout: 10))
    guard button("Read next").waitForExistence(timeout: 8) else {
      attachScreen("unexpectedOrder")
      return XCTFail("Missing next item in a three-book manual list")
    }
    capture("orderend", showing: "Read next")
    open("Read next")
    let document = all.matching(
      NSPredicate(format: "identifier IN %@", ["epub-reader-viewport", "pdf-reader-viewport"])
    ).firstMatch
    XCTAssertTrue(document.waitForExistence(timeout: 35))
    XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 45))
    attachScreen("nextBook")
  }

  @MainActor func testZZWalkSaveFilters() throws {
    try startIsolatedCatalog()
    open("Filters")
    if !named("Save as list").waitForExistence(timeout: 2) { open("EPUB") }
    open("Save as list")
    let field = app.textFields["Name"].firstMatch
    XCTAssertTrue(field.wait(for: \.isHittable, toEqual: true, timeout: 12))
    field.tap()
    field.typeText("Local books\n")
    capture("saveDialog", showing: "Create list")
    open("Create list")
    if button("Open").wait(for: \.isHittable, toEqual: true, timeout: 5) {
      button("Open").tap()
    } else {
      XCTAssertTrue(named("Saved to Lists").waitForNonExistence(timeout: 10))
      tab("Lists").tap()
      let place = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Your lists,'")).firstMatch
      if place.waitForExistence(timeout: 4) && !place.isSelected { place.tap() }
      open("Local books")
    }
    capture("savedList", showing: "More for this list")
    open("More for this list")
    open("Change filters")
    let name = app.textFields["List name"].firstMatch
    XCTAssertTrue(name.waitForExistence(timeout: 10))
    XCTAssertEqual(name.value as? String, "Local books")
    capture("saved", showing: "Save changes")
    open("Change filters")
    open("Done")
    XCTAssertTrue(name.wait(for: \.isHittable, toEqual: true, timeout: 10))
    name.tap()
    name.typeText(" today\n")
    let updated = try XCTUnwrap(name.value as? String)
    XCTAssertNotEqual(updated, "Local books")
    open("Save changes")
    XCTAssertTrue(named(updated).waitForExistence(timeout: 15))
  }
}
#endif
