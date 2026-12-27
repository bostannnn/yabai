#if targetEnvironment(simulator)
import UIKit
import XCTest

final class LoopLibraryViewTests: XCTestCase {
  override func setUpWithError() throws {
    try super.setUpWithError()
    continueAfterFailure = false
    let name = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? ""
    try XCTSkipUnless(name.hasPrefix("Loop QA "), "Requires a disposable Loop QA simulator")
  }

  @MainActor private func visible(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(element.wait(for: \.isHittable, toEqual: true, timeout: 15), element.identifier, file: file, line: line)
  }

  @MainActor private func named(_ name: String) -> XCUIElement {
    app.descendants(matching: .any).matching(
      NSPredicate(format: "label == %@ OR label BEGINSWITH %@", name, name + ",")
    ).firstMatch
  }

  @MainActor private func tap(_ element: XCUIElement) {
    visible(element)
    element.tap()
  }

  @MainActor private func capture(_ name: String) {
    // Let the popover or navigation slide finish after its controls become hittable.
    RunLoop.current.run(until: Date().addingTimeInterval(0.4))
    attachScreen(name)
  }

  @MainActor private func launch(kavita: Bool = true, large: Bool = false) {
    let ready = XCTDarwinNotificationExpectation(notificationName: "com.example.unifiedreader.syntheticLibraryReady")
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                           "-YabaiSeedSyntheticLibrary", "48", "-YabaiLoopViews"]
    if kavita { app.launchArguments.append("-YabaiSeedStartOnKavita") }
    if large { app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"] }
    app.launch()
    wait(for: [ready], timeout: 120)
    let tab = large ? self.tab("Library") : button("loop-dock-library")
    visible(tab)
    if !tab.isSelected { tab.tap() }
    foldLibraryList()
  }

  @MainActor private func view(_ key: String) -> XCUIElement {
    button("library-view-" + key)
  }

  @MainActor private func grid(_ suffix: String) -> XCUIElement {
    app.descendants(matching: .any)["library-grid-card-" + suffix].firstMatch
  }

  @MainActor private func heading(_ name: String, _ count: String) {
    let item = view("heading")
    XCTAssertTrue(item.waitForExistence(timeout: 15))
    XCTAssertTrue(app.frame.contains(item.frame), "\(item.frame)")
    XCTAssertTrue(item.wait(for: \.label, toEqual: name, timeout: 15))
    let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", count), object: item)
    wait(for: [expectation], timeout: 15)
  }

  /// Only an iPhone showed "In progress 8" on two lines, twenty points to the right: the button's frame was still right,
  /// so this looks at what is drawn.
  @MainActor private func headingStartsAtTheMargin(file: StaticString = #filePath, line: UInt = #line) throws {
    let shot = view("heading").screenshot().image
    let image = try XCTUnwrap(shot.cgImage)
    let data = try XCTUnwrap(image.dataProvider?.data)
    let bytes = try XCTUnwrap(CFDataGetBytePtr(data))
    let step = image.bitsPerPixel / 8
    let left = (0..<image.width).first { x in
      (0..<image.height).contains { y in
        (0..<3).contains { abs(Int(bytes[y * image.bytesPerRow + x * step + $0]) - Int(bytes[$0])) > 60 }
      }
    }
    XCTAssertLessThan(CGFloat(left ?? image.width) / shot.scale, 5, file: file, line: line)
  }

  /// At the largest text the test tool calls the heading covered, though nothing lies on it. Tap its place: the menu
  /// that opens is the proof.
  @MainActor private func openMenu() {
    let place = view("heading").coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
    place.tap()
    // A tap while the list still settles does nothing.
    if !view("all").waitForExistence(timeout: 5) { place.tap() }
  }

  @MainActor private func menu(kavita: Bool, selected: String = "all") {
    openMenu()
    var rows = [
      ("all", kavita ? "All titles" : "All books", kavita ? "21" : "24"),
      ("in-progress", "In progress", "8"),
      ("not-started", "Not started", kavita ? "11" : "15"),
      ("on-this-device", "On this device", "0")
    ]
    if kavita {
      rows += [("library-kavita:library:synthetic", "Harbour Press", "20"),
               ("library-kavita:library:night", "Night Comics", "1")]
    }
    for (key, name, count) in rows {
      let row = view(key)
      XCTAssertTrue(row.waitForExistence(timeout: 10), key)
      XCTAssertEqual(row.label, name)
      XCTAssertEqual(row.value as? String, count)
      XCTAssertEqual(row.isSelected, key == selected)
      XCTAssertEqual(row.isEnabled, key != "on-this-device")
    }
    if !kavita { XCTAssertFalse(view("library-kavita:library:night").exists) }
  }

  @MainActor func testLibraryViewsAndFinished() throws {
    XCUIDevice.shared.orientation = .portrait
    let savedEnvironment = app.launchEnvironment
    defer { app.launchEnvironment = savedEnvironment }
    app.launchEnvironment = ["YABAI_VIEWS_ID": UUID().uuidString]
    launch()
    heading("All titles", "21")
    capture("home")
    try headingStartsAtTheMargin()
    menu(kavita: true)
    capture("kavita-menu")
    tap(view("in-progress"))
    heading("In progress", "8")
    XCTAssertTrue(grid("kavita:item:synthetic-1").waitForExistence(timeout: 12))
    XCTAssertFalse(grid("kavita:item:synthetic-9").exists)
    XCTAssertFalse(grid("kavita:item:synthetic-10").exists)
    XCTAssertFalse(named("Clear all").exists)
    XCTAssertFalse(named("Remove In progress").exists)
    XCTAssertEqual(button("Filters").label, "Filters")
    XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Filters,'")).firstMatch.exists)
    capture("in-progress")
    try headingStartsAtTheMargin()
    menu(kavita: true, selected: "in-progress")
    tap(view("library-kavita:library:night"))
    heading("Night Comics", "1")
    XCTAssertTrue(grid("kavita:series:kavita:library:night::6").waitForExistence(timeout: 12))
    menu(kavita: true, selected: "library-kavita:library:night")
    tap(view("all"))
    heading("All titles", "21")
    openMenu()
    tap(view("in-progress"))
    heading("In progress", "8")
    tap(button("loop-dock-lists"))
    let want = button("Want to read")
    let finished = button("Finished")
    visible(want)
    visible(finished)
    let lists = app.buttons.matching(NSPredicate(format: "label IN %@", ["Want to read", "Stalled", "Finished"]))
    XCTAssertEqual(lists.allElementsBoundByIndex.map(\.label), ["Want to read", "Finished"])
    capture("lists")
    finished.tap()
    let series = button("Star Courier")
    visible(series)
    XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Star Courier'")).count, 1)
    XCTAssertEqual(series.value as? String, "4 issues")
    for fact in ["3 titles", "2 books", "1 series"] { XCTAssertTrue(named(fact).exists, fact) }
    XCTAssertFalse(named("Hide finished").exists)
    // The two rated books fill the first row and the series starts the second.
    for mark in ["4.5 ★", "4 ★"] {
      let rated = app.buttons.matching(NSPredicate(format: "value BEGINSWITH %@", mark)).firstMatch
      XCTAssertTrue(rated.waitForExistence(timeout: 10), mark)
      XCTAssertLessThanOrEqual(rated.frame.maxY, series.frame.minY, mark)
    }
    capture("finished")
    series.tap()
    visible(button("Back to source library"))
    visible(button("Unread first"))
    app.swipeUp()
    for issue in 21...24 {
      XCTAssertTrue(grid("kavita:item:synthetic-\(issue)").waitForExistence(timeout: 12))
    }
    backOrClose()
    heading("In progress", "8")
    openMenu()
    tap(view("all"))
    heading("All titles", "21")
    for (theme, shot) in [("High Contrast", "contrast-menu"), ("Paper", "paper-menu")] {
      tap(button("loop-dock-settings"))
      tap(named("Theme"))
      tap(named(theme))
      backOrClose()
      tap(button("loop-dock-library"))
      heading("All titles", "21")
      menu(kavita: true)
      capture(shot)
      tap(view("all"))
    }
  }

  @MainActor func testLibraryViewsAtTheLargestTextAndWithoutLibraries() throws {
    XCUIDevice.shared.orientation = .portrait
    let savedEnvironment = app.launchEnvironment
    defer { app.launchEnvironment = savedEnvironment }
    app.launchEnvironment = ["YABAI_VIEWS_ID": UUID().uuidString]
    launch(large: true)
    heading("All titles", "21")
    menu(kavita: true)
    capture("large-menu")
    app.terminate()
    app.launchEnvironment["YABAI_VIEWS_ID"] = UUID().uuidString
    launch(kavita: false)
    heading("All books", "24")
    menu(kavita: false)
    capture("grimmory-menu")
  }
}
#endif
