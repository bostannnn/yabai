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

  @MainActor func launch() {
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30))
    // A previous test may have stopped with the saved document still open.
    if element("Back to library").waitForExistence(timeout: 3) { open("Back to library") }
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
    let item = app.tabBars.buttons[label].firstMatch
    if item.waitForExistence(timeout: 2) { item.tap() }
    else { open(label) }
  }

  // XCTest audits the accessibility tree. VoiceOver speech and rotor interaction require separate review.
  @MainActor private func audit(_ screen: String) throws {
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
    let document = app.descendants(matching: .any).matching(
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

  @MainActor func test7SettingsAccessibility() throws {
    launch()
    showTab("Settings")
    XCTAssertTrue(element("Reading progress sync").waitForExistence(timeout: 15))
    defer { showTab("Library") }
    try audit("settings")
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
    open("Import a file")
    let cancel = button("Cancel")
    XCTAssertTrue(cancel.waitForExistence(timeout: 30))
    cancel.tap()
    XCTAssertTrue(element("Import a file").waitForExistence(timeout: 10))
    XCTAssertFalse(button("Choose file").exists)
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
