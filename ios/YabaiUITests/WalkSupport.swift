import XCTest

/// Shared helpers for the phone walkthrough (ios/reviews/phone-walkthrough-1.md).
/// Read-only by design: the tests navigate and look. They never delete, mark read or unread, sign out,
/// download, or type credentials. Book opens use books already in progress and return to the same page.
enum Walk {
  /// The app under test. `activate()` attaches to a running copy instead of relaunching it, so a
  /// trace attached to the process covers every test.
  @MainActor static let app = XCUIApplication(bundleIdentifier: "com.example.unifiedreader")

  /// `TEST_RUNNER_LOOP_FIXTURE_PORT` lets two walks run beside each other, each with its own server.
  static var server: String {
    "http://127.0.0.1:" + (ProcessInfo.processInfo.environment["LOOP_FIXTURE_PORT"] ?? "18785")
  }

  /// Tells `ios/scripts/loop-server-walks.py`, which runs every walk against one server, that this test begins, so the
  /// server starts afresh. Without that runner nothing answers, and nothing changes. `test` is `XCTestCase.name`.
  @MainActor static func begin(_ test: String) {
    // An earlier walk's app could still be asking for something.
    app.terminate()
    let walk = test.split(separator: " ").last.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "]")) } ?? ""
    guard let url = URL(string: server + "/fixture/walk/" + walk) else { return }
    var request = URLRequest(url: url, timeoutInterval: 4)
    request.httpMethod = "POST"
    // A simulator that has just started can lose the first message, and the walk would meet the wrong server.
    for _ in 0..<4 {
      let answered = XCTestExpectation(description: "The server is ready for \(walk)")
      URLSession.shared.dataTask(with: request) { _, response, _ in
        if response != nil { answered.fulfill() }
      }.resume()
      if XCTWaiter().wait(for: [answered], timeout: 5) == .completed { return }
    }
  }
}

enum ReaderWalkBook: String {
  case epub, comic

  var viewport: String { rawValue + "-reader-viewport" }
  var settingsClose: String { self == .epub ? "epub-preferences-sheet-close" : "comics-preferences-sheet-close" }
  var dockButton: String { self == .epub ? "reader-contents" : "reader-pages" }
  var dockClose: String { self == .epub ? "epub-toc-sheet-close" : "comic-pages-panel-close" }
}

extension XCTestCase {
  @MainActor
  var app: XCUIApplication { Walk.app }

  @MainActor
  func attachScreen(_ name: String) {
    let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
    mark("shot \(name)")
  }

  @MainActor
  func dumpTree(_ name: String) {
    let text = app.debugDescription
    let attachment = XCTAttachment(string: text)
    attachment.name = "tree-\(name)"
    attachment.lifetime = .keepAlways
    add(attachment)
    print("=== TREE \(name) ===\n\(text)\n=== END TREE \(name) ===")
  }

  @MainActor
  func look(_ name: String) {
    attachScreen(name)
    dumpTree(name)
  }

  func mark(_ text: String) {
    print(String(format: "WALK %.3f %@", Date().timeIntervalSince1970, text))
  }

  /// Taps the element when it shows within the timeout; logs and returns false otherwise.
  @MainActor @discardableResult
  func tapIf(_ element: XCUIElement, _ name: String, timeout: TimeInterval = 8) -> Bool {
    guard element.waitForExistence(timeout: timeout) else {
      mark("MISSING \(name)")
      return false
    }
    if !element.isHittable { mark("NOT-HITTABLE \(name)") }
    element.tap()
    mark("tap \(name)")
    return true
  }

  /// Measures from now until `element` exists; logs the time in ms.
  @MainActor @discardableResult
  func timeUntil(_ element: XCUIElement, _ name: String, timeout: TimeInterval = 30) -> Double? {
    let start = Date()
    let found = element.waitForExistence(timeout: timeout)
    let ms = Date().timeIntervalSince(start) * 1000
    mark(found ? String(format: "TIME %@ %.0f ms", name, ms) : "TIMEOUT \(name) after \(Int(timeout)) s")
    return found ? ms : nil
  }

  @MainActor
  func gridBook(_ prefix: String = "") -> XCUIElement {
    let cards = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-'"))
    if prefix.isEmpty { return cards.firstMatch }
    return cards.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
  }

  @MainActor
  func openGridBookActions(_ card: XCUIElement) {
    XCTAssertTrue(card.waitForExistence(timeout: 15))
    // A book further down can lie under the dock or below the screen. Go by its place first: asking whether something off the
    // screen can be tapped is a failure in itself. One that is only covered, by a page that is closing or by the offer to
    // save the password, stays where it is: scrolling would push it off the top.
    for _ in 0..<5 {
      declineSavingPassword()
      if card.frame.midY > app.frame.height * 0.8 { app.swipeUp(velocity: .slow) }
      else if card.wait(for: \.isHittable, toEqual: true, timeout: 3) { break }
    }
    XCTAssertTrue(card.wait(for: \.isHittable, toEqual: true, timeout: 15))
    card.press(forDuration: 0.8)
    let actions = button("Book actions")
    XCTAssertTrue(actions.waitForExistence(timeout: 10))
    // The system's context menu can report a row that is plainly on screen as not hittable, and on a busy Mac the
    // question alone ends the test.
    actions.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap()
    // A tap while the menu is still opening does nothing: it stays, and wants another.
    if !actions.waitForNonExistence(timeout: 4) {
      actions.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap()
    }
  }

  @MainActor
  func button(_ label: String) -> XCUIElement { app.buttons[label].firstMatch }

  var fixtureAddress: String { Walk.server }

  /// The system offers to save the password whenever the form gives way to another page.
  @MainActor
  func declineSavingPassword() {
    guard button("Not Now").exists else { return }
    button("Not Now").tap()
    // A tap while the offer is still sliding in does nothing.
    if !button("Not Now").waitForNonExistence(timeout: 3) { button("Not Now").tap() }
    XCTAssertTrue(button("Not Now").waitForNonExistence(timeout: 5))
  }

  @MainActor
  func tab(_ label: String) -> XCUIElement {
    let dock = button("loop-dock-" + label.lowercased())
    if dock.exists { return dock }
    let item = app.tabBars.buttons[label].firstMatch
    // The system tab bar minimises on a scroll down and then shows only the selected tab: scroll up once.
    var tries = 0
    while !item.exists, app.tabBars.firstMatch.exists, tries < 6 {
      app.swipeDown(velocity: .fast); tries += 1; _ = item.waitForExistence(timeout: 1.5)
    }
    return item
  }

  /// Opens a tab right after a launch. The test before may have ended in a reader, which comes back by itself.
  @MainActor
  func openTabAfterLaunch(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
    // The system tab bar keeps its buttons' names but can lose our identifiers, so the bar itself counts too.
    let up = app.descendants(matching: .any).matching(
      NSPredicate(format: "identifier IN %@ OR elementType == %lu", ["reader-back", "loop-dock-" + label.lowercased()],
                  XCUIElement.ElementType.tabBar.rawValue)
    ).firstMatch
    XCTAssertTrue(up.waitForExistence(timeout: 45), file: file, line: line)
    if readerElement("reader-back").exists { tapReaderControl("reader-back") }
    let item = tab(label)
    XCTAssertTrue(item.wait(for: \.isHittable, toEqual: true, timeout: 45), file: file, line: line)
    item.tap()
  }

  /// The system's own way back: a swipe from the left edge.
  @MainActor
  func swipeBack(_ height: CGFloat = 0.6) {
    let edge = app.coordinate(withNormalizedOffset: .init(dx: 0, dy: height))
    edge.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.8, dy: height)),
               withVelocity: .fast, thenHoldForDuration: 0)
  }

  /// A dismissed sheet can still be animating while its page becomes interactive.
  @MainActor
  func closeSheet(file: StaticString = #filePath, line: UInt = #line) {
    let close = button("Close")
    XCTAssertTrue(close.wait(for: \.isHittable, toEqual: true, timeout: 10), file: file, line: line)
    close.tap()
    XCTAssertTrue(close.waitForNonExistence(timeout: 10), file: file, line: line)
  }

  @MainActor
  func backOrClose() {
    for label in ["Back", "Close", "Done", "Cancel", "Back to source library"] where button(label).exists {
      button(label).tap()
      mark("tap \(label)")
      return
    }
    // Sheets name their close button after themselves ("Close book page").
    let close = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Close'")).firstMatch
    if close.exists {
      mark("tap \(close.label)")
      close.tap()
      return
    }
    mark("no Back/Close; swipe down")
    app.swipeDown()
  }

  @MainActor
  func readerElement(_ identifier: String) -> XCUIElement {
    app.descendants(matching: .any).matching(identifier: identifier).firstMatch
  }

  @MainActor
  func tapReaderControl(_ identifier: String) {
    let control = readerElement(identifier)
    guard control.wait(for: \.isHittable, toEqual: true, timeout: 45) else {
      XCTFail("Missing or covered reader control \(identifier)")
      return
    }
    control.tap()
    mark("tap \(identifier)")
  }

  // Readers currently open with their bars up. A middle tap toggles them in either direction.
  @MainActor
  func setReaderBars(visible: Bool) {
    let back = readerElement("reader-back")
    if back.exists != visible { tapAt(0.5, 0.5, "middle (bars)") }
    if visible {
      XCTAssertTrue(back.wait(for: \.isHittable, toEqual: true, timeout: 45))
    } else {
      XCTAssertTrue(back.waitForNonExistence(timeout: 45))
      XCTAssertTrue(readerElement("reader-page-slider").waitForNonExistence(timeout: 45))
    }
  }

  @MainActor
  func ready() {
    app.activate()
    if app.tabBars.firstMatch.waitForExistence(timeout: 20) { return }
    // A reader or a sheet is over the tabs: show the reader's bars and tap its Back arrow, or close a sheet.
    mark("ready: no tab bar, trying to leave")
    for label in ["search-cancel", "Close", "Done"] where button(label).exists { button(label).tap() }
    if app.tabBars.firstMatch.waitForExistence(timeout: 3) { return }
    setReaderBars(visible: true)
    tapReaderControl("reader-back")
    if !app.tabBars.firstMatch.waitForExistence(timeout: 20) { mark("ready: still no tab bar") }
  }
}

extension XCTestCase {
  @MainActor var libraryPileElement: XCUIElement { readerElement("library-pile") }

  @MainActor func expectFront(_ text: String) {
    let predicate = NSPredicate(format: "value CONTAINS %@", text)
    wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: libraryPileElement)], timeout: 20)
  }

  @MainActor func foldLibraryList() {
    let heading = readerElement("library-list-top")
    XCTAssertTrue(heading.waitForExistence(timeout: 20))
    // Right after a start the pile is still arriving, and XCTest fails outright when it asks an element in flight
    // whether it can be tapped. Let it land first, as the accessibility audit does.
    RunLoop.current.run(until: Date().addingTimeInterval(1.0))
    let pile = libraryPileElement
    guard pile.exists, pile.isHittable, pile.frame.maxY <= heading.frame.minY + 1 else { return }
    let y = heading.frame.minY
    let start = app.coordinate(withNormalizedOffset: .init(dx: 0.45, dy: 0.77))
    start.press(forDuration: 0.05, thenDragTo: start.withOffset(.init(dx: 0, dy: -pile.frame.height * 0.78)),
                withVelocity: .init(rawValue: 110), thenHoldForDuration: 0.2)
    XCTAssertLessThan(heading.frame.minY, y)
  }

  @MainActor func showBooksInProgress() {
    tapReaderControl("library-in-progress")
    XCTAssertTrue(button("library-view-heading").wait(for: \.label, toEqual: "In progress", timeout: 10))
    XCTAssertTrue(readerElement("library-continue").waitForExistence(timeout: 10))
  }

  @MainActor func pressFrontBook() {
    XCTAssertTrue(libraryPileElement.wait(for: \.isHittable, toEqual: true, timeout: 15))
    libraryPileElement.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.28)).press(forDuration: 0.8)
  }

  /// Scrolls the library back to the pile.
  @MainActor
  func toTop() {
    let scroll = app.scrollViews.firstMatch
    for _ in 0..<40 {
      if libraryPileElement.exists && libraryPileElement.isHittable { return }
      scroll.swipeDown(velocity: .fast)
    }
    mark("toTop gave up")
  }

  /// Opens the source menu and picks `name` (e.g. "Kavita").
  @MainActor
  func pickSource(_ name: String, from current: String) {
    tapIf(button(current), "source button \(current)")
    sleep(1)
    look("source-menu-\(name)")
    let item = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    if !tapIf(item, "source \(name)", timeout: 4) {
      let any = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", name)).element(boundBy: 0)
      tapIf(any, "source (any) \(name)", timeout: 2)
    }
  }

  /// Taps a point of the window, as a fraction of its size.
  @MainActor
  func tapAt(_ x: CGFloat, _ y: CGFloat, _ name: String) {
    app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).tap()
    mark("tapAt \(name)")
  }
}
