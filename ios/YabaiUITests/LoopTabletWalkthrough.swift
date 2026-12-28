#if targetEnvironment(simulator)
import UIKit
import XCTest

/// Run at standard and accessibility content sizes on a disposable Loop QA Catalog iPad.
extension LoopAcceptanceTests {
  @MainActor private func startTabletCatalog() throws {
    try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "Requires iPad")
    let name = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? ""
    try XCTSkipUnless(name.hasPrefix("Loop QA Catalog "), "Requires an isolated catalog")
    XCUIDevice.shared.orientation = .portrait
    let ready = XCTDarwinNotificationExpectation(notificationName: "com.example.unifiedreader.syntheticLibraryReady")
    app.launchEnvironment = ["YABAI_JOURNAL_ID": UUID().uuidString]
    defer { app.launchEnvironment = [:] }
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                           "-YabaiSeedSyntheticLibrary", "96", "-YabaiSeedStartOnKavita"]
    app.launch()
    wait(for: [ready], timeout: 90)
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 20))
    // The tool finds the buttons seconds before the simulator draws them. An empty page makes a tiny picture.
    let limit = Date().addingTimeInterval(30)
    while XCUIScreen.main.screenshot().pngRepresentation.count < 400_000, Date() < limit {
      RunLoop.current.run(until: Date().addingTimeInterval(0.5))
    }
    XCTAssertGreaterThan(XCUIScreen.main.screenshot().pngRepresentation.count, 400_000, "The page is still empty")
  }

  @MainActor private func tabletScreen(_ name: String) {
    RunLoop.current.run(until: Date().addingTimeInterval(0.8))
    attachScreen(name)
  }

  @MainActor private func tabletTab(_ name: String) {
    let dock = button("loop-dock-" + name.lowercased())
    let item = dock.exists ? dock : button(name)
    XCTAssertTrue(item.wait(for: \.isHittable, toEqual: true, timeout: 12))
    item.tap()
  }

  @MainActor func testTabletMotion() throws {
    try startTabletCatalog()
    try checkSystemMotion()
  }

  @MainActor func testTabletLibrary() throws {
    try startTabletCatalog()
    defer { XCUIDevice.shared.orientation = .portrait }
    let details = libraryPileElement
    XCTAssertTrue(details.wait(for: \.isHittable, toEqual: true, timeout: 15))
    // Let the launch transition finish before taking the matching pair of motion frames.
    RunLoop.current.run(until: Date().addingTimeInterval(1.5))
    tabletScreen("portrait-library")
    tabletScreen("portrait-later")
    pressFrontBook()
    tapReaderControl("Book page")
    let closeBook = button("Close book page")
    XCTAssertTrue(closeBook.waitForExistence(timeout: 10))
    let primary = button("book-page-primary")
    XCTAssertTrue(primary.wait(for: \.isHittable, toEqual: true, timeout: 10))
    XCTAssertGreaterThan(primary.frame.midX, app.frame.midX)
    tabletScreen("portrait-book")
    XCUIDevice.shared.orientation = .landscapeLeft
    XCTAssertTrue(primary.wait(for: \.isHittable, toEqual: true, timeout: 10))
    XCTAssertGreaterThan(primary.frame.midX, app.frame.midX)
    XCTAssertFalse(details.exists && details.isHittable)
    tabletScreen("wide-book")
    closeBook.tap()
    XCTAssertTrue(closeBook.waitForNonExistence(timeout: 10))
    tabletScreen("wide-library")
    let filters = element("Filters")
    for _ in 0..<4 where !filters.exists || !filters.isHittable { app.swipeUp() }
    XCTAssertTrue(filters.wait(for: \.isHittable, toEqual: true, timeout: 10))
    let toolbarX = button("Filters").frame.midX
    filters.tap()
    let status = element("Not started")
    XCTAssertTrue(status.waitForExistence(timeout: 10))
    tabletScreen("wide-filters")
    if button("Close filters").exists {
      // The pile lies hidden behind the filters. The test tool still lists it, so the picture shows that it is gone.
      XCTAssertLessThan(button("Close filters").frame.maxX, toolbarX)
      XCTAssertEqual(button("Filters").frame.midX, toolbarX, accuracy: 1)
      open("Close filters")
      XCTAssertTrue(details.wait(for: \.isHittable, toEqual: true, timeout: 10))
    } else {
      open("Close")
    }
    XCTAssertTrue(status.waitForNonExistence(timeout: 10))
    XCTAssertTrue(filters.wait(for: \.isHittable, toEqual: true, timeout: 10))
    tabletScreen("returned")
  }

  @MainActor func testTabletListsAndJournal() throws {
    try startTabletCatalog()
    defer { XCUIDevice.shared.orientation = .portrait }
    tabletTab("Lists")
    let tile = element("Want to read")
    XCTAssertTrue(tile.waitForExistence(timeout: 12))
    tabletScreen("portrait-lists")
    XCUIDevice.shared.orientation = .landscapeLeft
    XCTAssertTrue(tile.wait(for: \.isHittable, toEqual: true, timeout: 10))
    tabletScreen("wide-lists")
    tabletTab("Journal")
    open("Month")
    let previous = button("Previous period")
    XCTAssertTrue(previous.waitForExistence(timeout: 12))
    tabletScreen("wide-journal")
    open("Year")
    tabletScreen("wide-year")
    open("Month")
    XCUIDevice.shared.orientation = .portrait
    XCTAssertTrue(previous.wait(for: \.isHittable, toEqual: true, timeout: 10))
    XCTAssertTrue(button("Year").wait(for: \.isHittable, toEqual: true, timeout: 10))
    tabletScreen("portrait-journal")
    XCTAssertLessThanOrEqual(button("Year").frame.maxX, app.frame.maxX)
  }

  @MainActor func testTabletEmptyList() throws {
    try startTabletCatalog()
    tabletTab("Lists")
    open("Want to read")
    XCTAssertTrue(element("More for this list").waitForExistence(timeout: 10))
    let add = button("empty-list-add-books")
    XCTAssertTrue(add.waitForExistence(timeout: 12))
    for _ in 0..<4 where !add.isHittable { app.swipeUp() }
    XCTAssertTrue(add.isHittable)
    // One button of a phone's width at the page's start, not a strip across the tablet.
    XCTAssertGreaterThan(add.frame.width, 280)
    XCTAssertLessThan(add.frame.maxX, app.frame.midX + 1)
    tabletScreen("want")
    add.tap()
    XCTAssertTrue(button("Done").waitForExistence(timeout: 12))
    tabletScreen("add")
  }
}
#endif
