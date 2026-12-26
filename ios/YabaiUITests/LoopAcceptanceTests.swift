#if targetEnvironment(simulator)
import UIKit
import XCTest

/// Use a fresh simulator named "Loop QA …". Never submits a connection or changes a real account.
/// Copy the fixtures from docs/design/loop-system/implementation/native/fixtures to the
/// root of On My iPhone in Files. Run this class in order with parallel testing disabled.
final class LoopAcceptanceTests: XCTestCase {
  override func setUpWithError() throws {
    try super.setUpWithError()
    continueAfterFailure = false
    let name = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? ""
    try XCTSkipUnless(name.hasPrefix("Loop QA "), "Requires a disposable Loop QA simulator")
  }

  @MainActor func launch(returnToLibrary: Bool = true) {
    // A failed landscape check can leave the simulator in the rail layout.
    XCUIDevice.shared.orientation = .portrait
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30))
    // A previous test may have stopped with the saved document still open.
    if returnToLibrary {
      let landing = app.descendants(matching: .any).matching(
        NSPredicate(format: "label IN %@ OR identifier IN %@", ["Downloads", "Not now", "Back to library", "Add a server"],
                    ["loop-dock-library", "reader-back", "reader-opening", "epub-reader-viewport"])
      ).firstMatch
      XCTAssertTrue(landing.waitForExistence(timeout: 30))
      // A saved book comes back behind its opening screen, and in Scroll without its bars.
      XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 90))
      if readerElement("epub-reader-viewport").exists { setReaderBars(visible: true) }
      let library = app.buttons["loop-dock-library"].firstMatch
      if readerElement("reader-back").exists {
        tapReaderControl("reader-back")
        XCTAssertTrue(button("Downloads").waitForExistence(timeout: 20))
      } else if library.exists && !library.isSelected && library.isHittable {
        library.tap()
        XCTAssertTrue(button("Downloads").waitForExistence(timeout: 20))
      } else if element("Back to library").exists {
        open("Back to library")
        XCTAssertTrue(button("Downloads").waitForExistence(timeout: 20))
      } else if !library.exists && button("Add a server").exists && !button("Downloads").exists {
        open("Local")
        XCTAssertTrue(button("Downloads").waitForExistence(timeout: 20))
      }
    }
  }

  @MainActor func readingPosition(_ page: Int) -> XCUIElement {
    app.descendants(matching: .any).matching(
      NSPredicate(format: "identifier == %@ AND value == %@", "reader-page-slider", "Page \(page) of 4")
    ).firstMatch
  }

  @MainActor func element(_ label: String) -> XCUIElement {
    app.descendants(matching: .any).matching(
      NSPredicate(format: "label == %@ OR label BEGINSWITH %@", label, label + ",")
    ).firstMatch
  }

  @MainActor func open(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
    let item = element(label)
    XCTAssertTrue(item.waitForExistence(timeout: 12), "Missing \(label)", file: file, line: line)
    item.tap()
  }

  @MainActor private func showTab(_ label: String) {
    let dock = app.buttons["loop-dock-" + label.lowercased()].firstMatch
    if dock.exists {
      XCTAssertTrue(dock.isHittable)
      dock.tap()
      return
    }
    if label == "Library", button("Add a server").exists {
      open("Local")
      XCTAssertTrue(button("Downloads").waitForExistence(timeout: 20))
      return
    }
    let item = app.tabBars.buttons[label].firstMatch
    if item.waitForExistence(timeout: 2) { item.tap() }
    else { open(label) }
  }

  // XCTest audits the accessibility tree. VoiceOver speech and rotor interaction require separate review.
  @MainActor func audit(_ screen: String) throws {
    // Wait for the panel's presentation scale to settle before measuring hit regions and text.
    RunLoop.current.run(until: Date().addingTimeInterval(0.9))
    attachScreen("audit-" + screen)
    // Report every finding, and leave the screen normally even after an audit failure.
    continueAfterFailure = true
    defer { continueAfterFailure = false }
    try app.performAccessibilityAudit(for: [.sufficientElementDescription, .trait, .hitRegion, .textClipped]) { issue in
      print("AX \(screen) \(issue.compactDescription) \(issue.element?.label ?? "")")
      if let element = issue.element { print("AX frame \(element.frame)") }
      return false
    }
  }

  @MainActor func test0SetupAccessibility() throws {
    launch()
    XCTAssertTrue(button("Not now").waitForExistence(timeout: 30))
    for label in ["Kavita", "Grimmory", "Files on this device"] {
      XCTAssertTrue(element(label).isHittable, label)
    }
    try audit("setup")
  }

  @MainActor func test1FirstLaunchAndLocalLibrary() {
    launch()
    XCTAssertTrue(button("Not now").waitForExistence(timeout: 30))
    attachScreen("start")
    for server in ["Kavita", "Grimmory"] {
      open(server)
      let connect = button("Connect")
      XCTAssertTrue(connect.waitForExistence(timeout: 15))
      XCTAssertFalse(connect.isEnabled)
      XCTAssertTrue(app.secureTextFields.firstMatch.exists)
      attachScreen("connect-\(server)")
      if button("Add backup URL").exists { button("Add backup URL").tap() }
      XCTAssertTrue(element("Backup URL").exists || app.textFields.count >= 3)
      backOrClose()
      XCTAssertTrue(button("Not now").waitForExistence(timeout: 10))
    }
    open("Not now")
    XCTAssertTrue(element("Import a file").waitForExistence(timeout: 15))
    attachScreen("library")
    app.terminate()
    launch()
    XCTAssertTrue(element("Import a file").waitForExistence(timeout: 20))
    XCTAssertFalse(button("Not now").exists)
  }

  @MainActor func chooseFixture(_ title: String) {
    if !element("Import a file").waitForExistence(timeout: 3) { open("More options") }
    open("Import a file")
    XCTAssertTrue(button("Cancel").waitForExistence(timeout: 30))
    selectDocument(title)
  }

  @MainActor private func selectDocument(_ title: String) {
    // The failed reader still exposes the same book title beneath the Files sheet.
    let document = app.cells.matching(
      NSPredicate(format: "label BEGINSWITH %@", title)
    ).firstMatch
    if !document.exists {
      let browse = button("Browse")
      if browse.waitForExistence(timeout: 3), !browse.isSelected { browse.tap() }
      if button("Show Sidebar").exists { button("Show Sidebar").tap() }
      let local = element(UIDevice.current.userInterfaceIdiom == .pad ? "On My iPad" : "On My iPhone")
      if !local.waitForExistence(timeout: 3), browse.exists { browse.tap() }
      if local.waitForExistence(timeout: 3) { local.tap() }
    }
    XCTAssertTrue(document.waitForExistence(timeout: 10))
    // Aim at the file icon. The centre of a grid cell can be the gap above its caption.
    document.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.25)).tap()
    if !button("Cancel").waitForNonExistence(timeout: 4) {
      if button("Open").exists { button("Open").tap() }
      else if document.exists { document.doubleTap() }
    }
  }

  /// Requires Field Notes.pdf (four pages) in On My iPhone or On My iPad on the disposable simulator.
  @MainActor func test4ImportedPDF() {
    launch()
    chooseFixture("Field Notes")
    let next = button("Next page")
    XCTAssertTrue(next.waitForExistence(timeout: 30))
    XCTAssertTrue(readingPosition(1).waitForExistence(timeout: 20))
    next.tap()
    XCTAssertTrue(readingPosition(2).waitForExistence(timeout: 10))
    assertPaperVisible()
    attachScreen("pdf")
    XCUIDevice.shared.orientation = .landscapeLeft
    defer { XCUIDevice.shared.orientation = .portrait }
    XCTAssertTrue(readingPosition(2).waitForExistence(timeout: 10))
    XCTAssertGreaterThan(app.frame.width, app.frame.height)
    attachScreen("pdf-wide")
    open("Back to library")
    XCTAssertTrue(element("Field Notes").waitForExistence(timeout: 15))
    attachScreen("reading")
  }

  // The counter and previews can update even if the full page has zero size.
  // Field Notes has a cream background. Sample its centre, clear of the reader controls.
  @MainActor private func assertPaperVisible(file: StaticString = #filePath, line: UInt = #line) {
    for _ in 0..<5 {
      if let image = XCUIScreen.main.screenshot().image.cgImage,
         let patch = image.cropping(to: CGRect(x: image.width / 2, y: image.height / 2, width: 10, height: 10)),
         let sample = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
           space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) {
        sample.draw(patch, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        if let pixel = sample.data?.assumingMemoryBound(to: UInt8.self),
           pixel[0] > 220, pixel[1] > 210, pixel[2] > 190, pixel[0] > pixel[2] { return }
      }
      RunLoop.current.run(until: Date().addingTimeInterval(0.35))
    }
    attachScreen("missing-paper")
    XCTFail("Expected the rendered paper behind the controls", file: file, line: line)
  }

  @MainActor func test5ResumePDF() {
    launch()
    let card = element("Continue, Field Notes")
    XCTAssertTrue(card.waitForExistence(timeout: 20))
    card.tap()
    XCTAssertTrue(readingPosition(2).waitForExistence(timeout: 20))
    assertPaperVisible()
    attachScreen("resumed")
    open("Previous page")
    XCTAssertTrue(readingPosition(1).waitForExistence(timeout: 10))
    assertPaperVisible()
    attachScreen("first")
    open("Next page")
    XCTAssertTrue(readingPosition(2).waitForExistence(timeout: 10))
    assertPaperVisible()
    XCUIDevice.shared.orientation = .landscapeLeft
    defer { XCUIDevice.shared.orientation = .portrait }
    XCTAssertTrue(readingPosition(2).waitForExistence(timeout: 10))
    XCTAssertGreaterThan(app.frame.width, app.frame.height)
    attachScreen("rotated")
    open("Back to library")
    XCTAssertTrue(card.waitForExistence(timeout: 15))
    attachScreen("saved")
  }

  // SwiftUI reports the clipped viewport frame even when its bitmap is zoomed.
  // Measure the dark ink of the Field Notes heading and paragraph, excluding the chrome.
  @MainActor private func pdfInk() throws -> (count: Int, center: Double) {
    let image = try XCTUnwrap(XCUIScreen.main.screenshot().image.cgImage)
    let paper = try XCTUnwrap(image.cropping(to: CGRect(
      x: image.width / 12, y: image.height / 9, width: image.width * 5 / 6, height: image.height * 2 / 3)))
    let context = try XCTUnwrap(CGContext(data: nil, width: 300, height: 400, bitsPerComponent: 8,
      bytesPerRow: 300, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0))
    context.draw(paper, in: CGRect(x: 0, y: 0, width: 300, height: 400))
    let pixels = try XCTUnwrap(context.data?.assumingMemoryBound(to: UInt8.self))
    var count = 0, sum = 0
    for i in 0..<(300 * 400) where pixels[i] < 160 {
      count += 1
      sum += i / 300
    }
    return (count, Double(sum) / Double(max(1, count)))
  }

  @MainActor func test5ZoomAndPanPDF() throws {
    launch()
    open("Continue, Field Notes")
    XCTAssertTrue(readingPosition(2).waitForExistence(timeout: 20))
    assertPaperVisible()
    let fitted = try pdfInk()
    XCTAssertGreaterThan(fitted.count, 100)
    let title = app.coordinate(withNormalizedOffset: .init(dx: 0.19, dy: 0.24))
    title.doubleTap()
    RunLoop.current.run(until: Date().addingTimeInterval(0.7))
    let zoomed = try pdfInk()
    attachScreen("pdf-zoom")
    XCTAssertGreaterThan(zoomed.count, fitted.count * 3 / 2)
    let center = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
    center.press(forDuration: 0.15, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.66)),
                 withVelocity: .slow, thenHoldForDuration: 0.3)
    let panned = try pdfInk()
    attachScreen("pdf-pan")
    XCTAssertGreaterThan(panned.center, zoomed.center + 20)
    center.doubleTap()
    RunLoop.current.run(until: Date().addingTimeInterval(0.7))
    XCTAssertTrue(readingPosition(2).waitForExistence(timeout: 10))
    assertPaperVisible()
    attachScreen("pdf-reset")
    let reset = try pdfInk()
    XCTAssertEqual(reset.center, fitted.center, accuracy: 3)
    XCTAssertEqual(Double(reset.count), Double(fitted.count), accuracy: Double(fitted.count) * 0.1)
    open("Back to library")
  }

  @MainActor func test8ReadingHeaderAndTabs() {
    launch()
    let card = element("Continue, Field Notes")
    XCTAssertTrue(card.waitForExistence(timeout: 20))
    XCTAssertTrue(button("Downloads").isHittable)
    attachScreen("header-start")
    RunLoop.current.run(until: Date().addingTimeInterval(1.7))
    attachScreen("header-later")
    for label in ["Lists", "Journal", "Settings"] {
      showTab(label)
      attachScreen("loop-" + label.lowercased())
    }
    open("Theme")
    XCTAssertTrue(element("Graphite").waitForExistence(timeout: 10))
    attachScreen("loop-theme")
    backOrClose()
    showTab("Library")
    XCTAssertTrue(card.waitForExistence(timeout: 10))
    open("Hide shelves")
    XCTAssertTrue(element("Show shelves").waitForExistence(timeout: 10))
    attachScreen("collapsed")
    open("Show shelves")
    XCTAssertTrue(card.waitForExistence(timeout: 10))
  }

  // Requires the local PDF, CBZ and EPUB fixtures. Never creates a remote connection.
  @MainActor func test9LocalPanels() {
    launch()
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 20))
    attachScreen("panel-library")
    open("Downloads")
    XCTAssertTrue(element("Nothing in the queue").waitForExistence(timeout: 12))
    attachScreen("downloads-empty")
    open("Browse library")
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 10))
    if button("Hide shelves").waitForExistence(timeout: 3) { open("Hide shelves") }
    defer {
      if button("Show shelves").exists && button("Show shelves").isHittable { open("Show shelves") }
    }
    open("Sort by Last read")
    XCTAssertTrue(element("Cover size").waitForExistence(timeout: 10))
    attachScreen("order")
    open("Done")
    open("Filters")
    XCTAssertTrue(element("Format").waitForExistence(timeout: 10))
    attachScreen("filters")
    open("PDF")
    XCTAssertTrue(element("Clear all").waitForExistence(timeout: 10))
    attachScreen("filters-picked")
    open("Clear all")
    XCTAssertTrue(element("Clear all").waitForNonExistence(timeout: 10))
    closeSheet()
    XCTAssertTrue(button("Filters").wait(for: \.isHittable, toEqual: true, timeout: 10))
  }

  @MainActor func test9SearchLocalBooks() {
    launch()
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 20))
    showTab("Search")
    let field = app.textFields["library-search-field"].firstMatch
    XCTAssertTrue(field.waitForExistence(timeout: 10))
    XCTAssertTrue(element("Recently read").waitForExistence(timeout: 10))
    XCTAssertTrue(element("Field Notes").waitForExistence(timeout: 10))
    XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Show all '")).firstMatch.exists)
    XCTAssertFalse(app.buttons.matching(NSPredicate(format: "value CONTAINS 'Resume from saved location'")).firstMatch.exists)
    attachScreen("search")
    field.tap()
    field.typeText("zzzznomatch")
    XCTAssertTrue(element("No matches").waitForExistence(timeout: 10))
    attachScreen("miss")
    // The field's clear icon has the same spoken name.
    let clear = button("search-empty-clear")
    XCTAssertTrue(clear.wait(for: \.isHittable, toEqual: true, timeout: 10))
    XCTAssertEqual(clear.label, "Clear search")
    clear.tap()
    XCTAssertTrue(element("No matches").waitForNonExistence(timeout: 10))
    field.tap()
    field.typeText("Field")
    let showAll = button("Show all 1 in All books")
    XCTAssertTrue(showAll.wait(for: \.isHittable, toEqual: true, timeout: 10))
    XCTAssertTrue(element("Books").exists)
    XCTAssertTrue(element("Field Notes").exists)
    if app.keyboards.firstMatch.exists {
      XCTAssertLessThanOrEqual(showAll.frame.maxY, app.keyboards.firstMatch.frame.minY)
    }
    attachScreen("hits")
    showAll.tap()
    XCTAssertTrue(field.waitForNonExistence(timeout: 10))
    XCTAssertTrue(button("Clear search").waitForExistence(timeout: 10))
    XCTAssertTrue(element("Field Notes").waitForExistence(timeout: 10))
    attachScreen("results")
    open("Clear search")
    XCTAssertTrue(button("Clear search").waitForNonExistence(timeout: 10))
    showTab("Search")
    let reopened = app.textFields["library-search-field"].firstMatch
    guard reopened.waitForExistence(timeout: 10) else {
      attachScreen("search-reopen-failure")
      return XCTFail("Search did not reopen after clearing results")
    }
    XCTAssertTrue(element("Recently read").waitForExistence(timeout: 10))
    attachScreen("search-reopened")
    open("Close search")
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 10))
  }

  @MainActor func test9WideLists() throws {
    try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "Requires iPad")
    launch()
    showTab("Lists")
    XCTAssertTrue(element("Search lists and books").waitForExistence(timeout: 15))
    XCUIDevice.shared.orientation = .landscapeLeft
    defer { XCUIDevice.shared.orientation = .portrait }
    XCTAssertTrue(button("Add a server").waitForExistence(timeout: 10))
    let tile = element("Want to read")
    XCTAssertTrue(tile.waitForExistence(timeout: 10))
    XCTAssertLessThan(tile.frame.width, app.frame.width / 4)
    attachScreen("wide-lists")
  }

  @MainActor func test9WideLibrary() throws {
    try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "Requires iPad")
    launch()
    let card = element("Continue, Field Notes")
    XCTAssertTrue(card.waitForExistence(timeout: 20))
    XCUIDevice.shared.orientation = .landscapeLeft
    defer { XCUIDevice.shared.orientation = .portrait }
    XCTAssertTrue(element("Filters").waitForExistence(timeout: 15))
    XCTAssertTrue(button("Add a server").waitForExistence(timeout: 10))
    let heading = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Continue reading")).firstMatch
    XCTAssertTrue(heading.waitForExistence(timeout: 10))
    XCTAssertLessThan(heading.frame.midY, card.frame.minY)
    XCTAssertTrue(button("Details").isHittable)
    attachScreen("wide-library")
    let toolbarX = button("Filters").frame.midX
    open("Filters")
    XCTAssertTrue(button("Close filters").waitForExistence(timeout: 12))
    XCTAssertFalse(card.exists && card.isHittable)
    XCTAssertLessThan(button("Close filters").frame.maxX, toolbarX)
    XCTAssertEqual(button("Filters").frame.midX, toolbarX, accuracy: 1)
    attachScreen("wide-filters")
    open("Close filters")
    XCTAssertTrue(card.wait(for: \.isHittable, toEqual: true, timeout: 10))
    showTab("Lists")
    XCTAssertTrue(element("Search lists and books").waitForExistence(timeout: 10))
    open("Local")
    XCTAssertTrue(card.waitForExistence(timeout: 10))
  }

  // Only for the disposable simulator after moving its imported copy out of the app container.
  @MainActor func test9RecoverMissingCopy() throws {
    launch()
    open("Continue, Field Notes")
    try XCTSkipUnless(element("Import again").waitForExistence(timeout: 15), "Requires missing PDF fixture")
    attachScreen("missing-copy")
    open("Import again")
    XCTAssertTrue(button("Cancel").waitForExistence(timeout: 25))
    selectDocument("Field Notes")
    XCTAssertTrue(readingPosition(2).waitForExistence(timeout: 25))
    assertPaperVisible()
    attachScreen("recovered-copy")
    open("Back to library")
  }

  @MainActor func test6LargeLibrary() {
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                           "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"]
    app.launch()
    let card = element("Continue, Field Notes")
    XCTAssertTrue(card.waitForExistence(timeout: 20))
    XCTAssertTrue(card.isHittable)
    attachScreen("large-library")
    showTab("Settings")
    XCTAssertTrue(element("Reading progress sync").waitForExistence(timeout: 10))
    attachScreen("large-settings")
    showTab("Library")
  }

  @MainActor func test7LibraryAccessibility() throws {
    launch()
    XCTAssertTrue(element("Continue, Field Notes, 50%").waitForExistence(timeout: 20))
    try audit("library")
  }

  @MainActor func test7LandscapeFiltersAccessibility() throws {
    try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "Requires iPad")
    launch()
    XCUIDevice.shared.orientation = .landscapeLeft
    defer { XCUIDevice.shared.orientation = .portrait }
    let filters = button("Filters")
    XCTAssertGreaterThan(app.frame.width, app.frame.height)
    try audit("landscape")
    // At accessibility sizes the shelves stack above the catalog.
    for _ in 0..<3 {
      if filters.exists && filters.isHittable { break }
      app.swipeUp()
    }
    XCTAssertTrue(filters.wait(for: \.isHittable, toEqual: true, timeout: 10))
    filters.tap()
    XCTAssertTrue(element("Not started").waitForExistence(timeout: 10))
    try audit("filters")
    let close = button("Close filters")
    if close.exists { close.tap() } else { open("Close") }
    XCTAssertTrue(element("Not started").waitForNonExistence(timeout: 10))
    attachScreen("after-filters")
    XCTAssertTrue(filters.wait(for: \.isHittable, toEqual: true, timeout: 10))
  }

  @MainActor func test7SettingsAccessibility() throws {
    launch()
    showTab("Settings")
    XCTAssertTrue(element("Reading progress sync").waitForExistence(timeout: 15))
    defer { showTab("Library") }
    try audit("settings")
    let version = element("Version")
    for _ in 0..<4 {
      if version.exists && version.isHittable { break }
      app.swipeUp()
    }
    XCTAssertTrue(version.isHittable)
    XCTAssertFalse((version.value as? String ?? "").isEmpty)
    XCTAssertNotEqual(version.elementType, .button)
    try audit("version")
  }

  @MainActor func test7ReaderAccessibility() throws {
    launch()
    open("Continue, Field Notes")
    XCTAssertTrue(readingPosition(2).waitForExistence(timeout: 20))
    defer { open("Back to library") }
    let position = element("Reading position")
    XCTAssertTrue(position.waitForExistence(timeout: 10))
    XCTAssertEqual(position.value as? String, "Page 2 of 4")
    try audit("reader")
  }

  @MainActor func test2PickerCancellation() {
    launch()
    open("More options")
    XCTAssertTrue(element("Library options").waitForExistence(timeout: 10))
    attachScreen("options")
    open("Import a file")
    let cancel = button("Cancel")
    XCTAssertTrue(cancel.waitForExistence(timeout: 45))
    attachScreen("files")
    cancel.tap()
    XCTAssertTrue(element("Import a file").waitForExistence(timeout: 10))
    XCTAssertFalse(button("Choose file").exists)
    XCTAssertFalse(button("Choose another").exists)
  }

  @MainActor func test2SourceChoices() throws {
    try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "Requires the compact source menu")
    launch()
    open("Local")
    let local = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Local,")).firstMatch
    let addServer = button("Add a server")
    let order = button("Source order")
    for row in [local, addServer, order] {
      XCTAssertTrue(row.wait(for: \.isHittable, toEqual: true, timeout: 10))
    }
    XCTAssertLessThanOrEqual(local.frame.maxY, addServer.frame.minY)
    XCTAssertLessThanOrEqual(addServer.frame.maxY, order.frame.minY)
    attachScreen("switcher")
    local.tap()
    XCTAssertTrue(order.waitForNonExistence(timeout: 10))
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 10))
    open("Local")
    open("Add a server")
    XCTAssertTrue(element("Kavita").waitForExistence(timeout: 10))
    attachScreen("addsource")
    backOrClose()
    open("Local")
    open("Source order")
    XCTAssertTrue(element("Grimmory").waitForExistence(timeout: 10))
    XCTAssertTrue(button("Move Local up").exists || button("Move Local down").exists)
    attachScreen("sourceOrder")
    backOrClose()
    open("Kavita")
    XCTAssertTrue(button("Connect").waitForExistence(timeout: 12))
    XCTAssertFalse(button("Connect").isEnabled)
    attachScreen("signIn")
    backOrClose()
    showTab("Library")
  }

  /// Requires Coastal Route.cbl in the same local Files folder as the document fixtures.
  @MainActor func test9ReadingOrderFile() {
    launch()
    importCoastalRoute()
  }

  @MainActor func importCoastalRoute() {
    showTab("Lists")
    open("New list")
    open("Import a reading order")
    XCTAssertTrue(button("Cancel").waitForExistence(timeout: 30))
    selectDocument("Coastal Route")
    XCTAssertTrue(element("Coastal Route").waitForExistence(timeout: 15))
    attachScreen("importcbl")
    XCTAssertTrue(app.descendants(matching: .any).matching(
      NSPredicate(format: "label CONTAINS %@", "Orbit QA")
    ).firstMatch.waitForExistence(timeout: 10))
  }

  @MainActor func test9LibraryOptionsAndBookActions() {
    launch()
    open("More options")
    XCTAssertTrue(element("Sort and display").waitForExistence(timeout: 10))
    attachScreen("options")
    open("Sort and display")
    XCTAssertTrue(element("Cover size").waitForExistence(timeout: 10))
    attachScreen("options-sort")
    open("Done")
    if button("Hide shelves").exists { open("Hide shelves") }
    defer { if button("Show shelves").isHittable { open("Show shelves") } }
    openGridBookActions(gridBook())
    XCTAssertTrue(element("Book details").waitForExistence(timeout: 10))
    attachScreen("quick-sheet")
    open("Book details")
    XCTAssertTrue(element("Close book page").waitForExistence(timeout: 10))
    open("Close book page")
  }

  @MainActor func test9ShelfBrowserWalkthrough() throws {
    launch()
    if button("Show shelves").exists { open("Show shelves") }
    try XCTSkipUnless(element("See all").waitForExistence(timeout: 10), "Requires a populated reading shelf")
    if element("In progress").exists { open("In progress") }
    open("See all")
    let options = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sort and view'")).firstMatch
    XCTAssertTrue(options.waitForExistence(timeout: 10))
    attachScreen("shelf-original")
    options.tap()
    XCTAssertTrue(element("List").waitForExistence(timeout: 10))
    let previousSize = ["Tiny", "Small", "Medium", "Large", "Huge"].first { button($0).isSelected }
    open("Large")
    attachScreen("shelfSort")
    open("Done")
    XCTAssertTrue(button("Done").waitForNonExistence(timeout: 10))
    attachScreen("shelf")
    options.tap()
    if let previousSize, previousSize != "Large" { open(previousSize) }
    open("List")
    XCTAssertTrue(element("Cover size").waitForNonExistence(timeout: 10))
    attachScreen("rows")
    options.tap()
    open("Grid")
    XCTAssertTrue(options.waitForExistence(timeout: 10))
    backOrClose()
  }

  @MainActor func test9AppearanceAndFilterResults() throws {
    launch()
    showTab("Settings")
    if !element("Theme").exists { backOrClose() }
    open("Theme")
    XCTAssertTrue(element("Graphite").waitForExistence(timeout: 10))
    attachScreen("themes")
    backOrClose()
    showTab("Library")
    if button("Show shelves").exists { open("Show shelves") }
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 10))
    attachScreen("before-filter")
    open("Hide shelves")
    defer { if button("Show shelves").isHittable { open("Show shelves") } }
    open("Filters")
    try XCTSkipUnless(element("PDF").waitForExistence(timeout: 10), "Requires an imported PDF")
    open("PDF")
    let apply = app.buttons.matching(NSPredicate(format: "label MATCHES 'Show [0-9]+ books?'")).firstMatch
    XCTAssertTrue(apply.waitForExistence(timeout: 10))
    apply.tap()
    XCTAssertTrue(apply.waitForNonExistence(timeout: 10))
    attachScreen("applied")
    open("Filters")
    open("Clear all")
    XCTAssertTrue(element("Clear all").waitForNonExistence(timeout: 10))
    open("Close")
  }

  @MainActor func test9CancelRemoval() throws {
    launch()
    if button("Hide shelves").exists { open("Hide shelves") }
    defer { if button("Show shelves").isHittable { open("Show shelves") } }
    let firstBook = gridBook()
    XCTAssertTrue(firstBook.waitForExistence(timeout: 10))
    let selectedTitle = firstBook.label
    openGridBookActions(firstBook)
    open("Book details")
    try XCTSkipUnless(element("Remove from library").waitForExistence(timeout: 10), "Needs a local book")
    open("Remove from library")
    XCTAssertTrue(button("Cancel").waitForExistence(timeout: 10))
    let remove = button("Remove")
    XCTAssertTrue(remove.waitForExistence(timeout: 10))
    XCTAssertLessThan(button("Cancel").frame.maxY, remove.frame.minY)
    attachScreen("remove")
    open("Cancel")
    XCTAssertTrue(button("Cancel").waitForNonExistence(timeout: 10))
    XCTAssertTrue(element("Close book page").waitForExistence(timeout: 10))
    open("Close book page")
    XCTAssertTrue(button(selectedTitle).waitForExistence(timeout: 10))
  }

  @MainActor func test9SettingsWalkthrough() {
    launch()
    showTab("Settings")
    if !element("Theme").exists { backOrClose() }
    open("Tags")
    XCTAssertTrue(element("Local").waitForExistence(timeout: 10))
    attachScreen("tags")
    backOrClose()
    app.swipeUp()
    open("Translation")
    XCTAssertTrue(element("Device languages").waitForExistence(timeout: 10))
    attachScreen("translation")
    if element("DeepL key").exists {
      open("DeepL key")
      let check = button("Check and save")
      XCTAssertTrue(check.waitForExistence(timeout: 10))
      XCTAssertFalse(check.isEnabled)
      attachScreen("key")
      open("Cancel")
      XCTAssertTrue(check.waitForNonExistence(timeout: 10))
    }
    open("Device languages")
    XCTAssertTrue(button("Close").waitForExistence(timeout: 10))
    attachScreen("languages")
    button("Close").tap()
    XCTAssertTrue(button("Close").waitForNonExistence(timeout: 10))
    backOrClose()
    if !element("Open-source licenses").isHittable { app.swipeUp() }
    open("Open-source licenses")
    let font = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Manrope'")).firstMatch
    XCTAssertTrue(font.waitForExistence(timeout: 10))
    attachScreen("licenses")
    font.tap()
    XCTAssertTrue(element("Manrope").waitForExistence(timeout: 10))
    attachScreen("notice")
    backOrClose()
    backOrClose()
    showTab("Library")
  }

  /// Uses the local EPUB from SyntheticReaderBooks on a disposable simulator.
  @MainActor func test9TypographyWalkthrough() throws {
    launch()
    if button("Show shelves").exists { open("Show shelves") }
    let cover = readerElement("library-shelf-card-document-f60b1a8c")
    if !cover.exists && element("In progress").exists { open("In progress") }
    try XCTSkipUnless(cover.waitForExistence(timeout: 10), "Requires the synthetic Harbour Lights EPUB")
    XCTAssertTrue(cover.wait(for: \.isHittable, toEqual: true, timeout: 15))
    cover.tap()
    XCTAssertTrue(readerElement("epub-reader-viewport").waitForExistence(timeout: 40))
    XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 30))
    setReaderBars(visible: true)
    tapReaderControl("reader-settings")
    XCTAssertTrue(readerElement("epub-preferences-sheet-close").waitForExistence(timeout: 20))
    open("Text")
    if !button("Increase Text size").exists { open("Custom") }
    XCTAssertTrue(button("Increase Text size").waitForExistence(timeout: 10))
    attachScreen("text")
    open("Increase Text size")
    XCTAssertTrue(element("105%").waitForExistence(timeout: 10))
    attachScreen("larger")
    open("Decrease Text size")
    XCTAssertTrue(element("100%").waitForExistence(timeout: 10))
    open("Font")
    XCTAssertTrue(button("Back").waitForExistence(timeout: 10))
    attachScreen("fonts")
    open("Back")
    open("Spacing")
    attachScreen("spacing")
    open("Page")
    attachScreen("paper")
    open("Layout")
    attachScreen("reader-layout")
    tapReaderControl("epub-preferences-sheet-close")
    setReaderBars(visible: true)
    tapReaderControl("reader-back")
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 20))
  }

  /// Local synthetic comic only. The last page stays open; the turn after it opens Finished, without rating.
  @MainActor func test9ZFinishedComic() throws {
    launch()
    if button("Show shelves").exists { open("Show shelves") }
    let cover = readerElement("library-shelf-card-comic-bceb809c")
    if !cover.waitForExistence(timeout: 3), element("Finished").exists { open("Finished") }
    try XCTSkipUnless(cover.waitForExistence(timeout: 10), "Requires the synthetic Signal Flags comic")
    attachScreen("comic-shelf")
    cover.tap()
    XCTAssertTrue(readerElement("comic-reader-viewport").waitForExistence(timeout: 30))
    setReaderBars(visible: true)
    let slider = readerElement("reader-page-slider")
    XCTAssertTrue(slider.waitForExistence(timeout: 10))
    attachScreen("comic-reader")
    let last = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.998, dy: 0.5))
    slider.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5))
      .press(forDuration: 0.15, thenDragTo: last)
    XCTAssertFalse(element("Your rating").waitForExistence(timeout: 3))
    attachScreen("comic-last")
    tapAt(0.90, 0.5, "advance")
    XCTAssertTrue(element("Your rating").waitForExistence(timeout: 10))
    attachScreen("finished")
    open("Back to library")
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 15))
  }

  @MainActor func test9BookContextMenu() {
    launch()
    let card = app.descendants(matching: .any)
      .matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-'")).firstMatch
    if button("Hide shelves").exists { open("Hide shelves") }
    defer { if button("Show shelves").isHittable { open("Show shelves") } }
    XCTAssertTrue(card.waitForExistence(timeout: 12))
    card.press(forDuration: 1.2)
    XCTAssertTrue(element("Book page").waitForExistence(timeout: 10))
    attachScreen("quick")
    open("Book page")
    XCTAssertTrue(element("Close book page").waitForExistence(timeout: 10))
    attachScreen("book-page")
    open("Close book page")
    XCTAssertTrue(card.waitForExistence(timeout: 10))
  }

  @MainActor func test9SelectedBooks() {
    launch()
    if button("Hide shelves").exists { open("Hide shelves") }
    open("More options")
    open("Select books")
    open("Select all")
    let more = button("More for the selected books")
    XCTAssertTrue(more.wait(for: \.isEnabled, toEqual: true, timeout: 12))
    attachScreen("selected")
    more.tap()
    XCTAssertTrue(element("Mark unread").waitForExistence(timeout: 10))
    attachScreen("selected-actions")
    open("Close")
    open("Cancel selection")
    if button("Show shelves").exists { open("Show shelves") }
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 10))
  }

  @MainActor func test9JournalPeriod() {
    launch()
    showTab("Journal")
    open("Year")
    XCTAssertTrue(element("Reading time").waitForExistence(timeout: 12))
    attachScreen("journal-year")
    open("Month")
    XCTAssertTrue(element("Reading time").waitForExistence(timeout: 12))
    attachScreen("journal-month")
    showTab("Library")
  }

  @MainActor func test9MembershipAndListDraft() {
    launch()
    let card = app.descendants(matching: .any)
      .matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-'")).firstMatch
    if button("Hide shelves").exists { open("Hide shelves") }
    XCTAssertTrue(card.wait(for: \.isHittable, toEqual: true, timeout: 15))
    attachScreen("browse-grid")
    card.press(forDuration: 1.2)
    open("Book page")
    XCTAssertTrue(element("Close book page").waitForExistence(timeout: 10))
    open("Add to list")
    XCTAssertTrue(element("Want to read").waitForExistence(timeout: 10))
    attachScreen("membership")
    open("Done")
    if element("Close book page").waitForExistence(timeout: 4) { open("Close book page") }
    if button("Show shelves").exists { open("Show shelves") }
    showTab("Lists")
    XCTAssertTrue(element("Want to read").waitForExistence(timeout: 10))
    attachScreen("lists-overview")
    open("New list")
    XCTAssertTrue(element("Smart list").waitForExistence(timeout: 10))
    attachScreen("list-choices")
    open("List")
    let name = app.textFields.firstMatch
    XCTAssertTrue(name.wait(for: \.isHittable, toEqual: true, timeout: 10))
    name.tap()
    name.typeText("Weekend reading")
    XCTAssertTrue(button("Create list").isEnabled)
    attachScreen("list-draft")
    open("Close")
    XCTAssertTrue(element("Want to read").waitForExistence(timeout: 10))
    showTab("Library")
  }

  @MainActor func test3TabsAndSettings() {
    launch()
    XCTAssertTrue(element("Import a file").waitForExistence(timeout: 20))
    attachScreen("empty-library")
    for label in ["Lists", "Journal", "Settings"] {
      showTab(label)
      attachScreen(label.lowercased())
    }
    open("Reading progress sync")
    XCTAssertTrue(element("Everything is uploaded").waitForExistence(timeout: 10))
    attachScreen("uploads")
    backOrClose()
    open("Filter chips")
    XCTAssertTrue(element("Reading status").waitForExistence(timeout: 10))
    attachScreen("filters")
    let move = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Move '")).firstMatch
    XCTAssertTrue(move.waitForExistence(timeout: 10))
    move.tap()
    open("Move down")
    open("Reset")
    backOrClose()
    open("Theme")
    XCTAssertTrue(element("Graphite").waitForExistence(timeout: 10))
    open("Graphite")
    attachScreen("themes")
    backOrClose()
    XCTAssertTrue(element("Theme").waitForExistence(timeout: 10))
    attachScreen("dark-settings")
    showTab("Library")
    XCTAssertTrue(element("Import a file").waitForExistence(timeout: 10))
    XCUIDevice.shared.orientation = .landscapeLeft
    defer { XCUIDevice.shared.orientation = .portrait }
    XCTAssertTrue(element("Import a file").waitForExistence(timeout: 12))
    if UIDevice.current.userInterfaceIdiom == .pad {
      XCTAssertGreaterThan(app.frame.width, app.frame.height)
      attachScreen("landscape")
    } else {
      XCTAssertLessThan(app.frame.width, app.frame.height)
      attachScreen("portrait-library")
    }
  }
}
#endif
