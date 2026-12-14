#if targetEnvironment(simulator)
import XCTest

/// A clean, portrait simulator, default typography and Local selected (same setup as W10).
final class W12ReaderFixesTests: XCTestCase {
  override func setUp() { continueAfterFailure = false }

  @MainActor private func open(_ format: String, launch: Bool = true) {
    if launch {
      #if os(iOS)
      XCUIDevice.shared.orientation = .portrait
      #endif
      let seeded = XCTDarwinNotificationExpectation(notificationName: "com.example.unifiedreader.syntheticLibraryReady")
      app.launchArguments = ["-YabaiSeedSyntheticLibrary", "9"]
      app.launch()
      wait(for: [seeded], timeout: 120)
      let restored = app.descendants(matching: .any).matching(NSPredicate(
        format: "identifier IN %@", ["epub-reader-viewport", "comic-reader-viewport", "pdf-reader-viewport",
          "reader-opening", "reader-back"])).firstMatch
      let limit = Date().addingTimeInterval(60)
      while !restored.exists && !app.tabBars.firstMatch.exists && Date() < limit { sleep(1) }
      if restored.exists || restored.waitForExistence(timeout: 2) {
        XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 60))
        setReaderBars(visible: true)
        leave()
      }
    }
    let tabs = app.tabBars.firstMatch
    XCTAssertTrue(tabs.waitForExistence(timeout: 120))
    let item = switch format {
    case "pdf": "document-ec275520"
    case "comic": "comic-bceb809c"
    default: "document-f60b1a8c"
    }
    var cover = readerElement("library-shelf-card-" + item)
    if !cover.waitForExistence(timeout: 5) {
      // On repeat runs, returning to page 1 leaves a real PAGE bookmark and the library moves "Just started"
      // books out of the In progress strip; the strip is also lazy, so a card past its edge is not in the tree.
      // All books always has every card.
      cover = readerElement("library-grid-card-" + item)
      for _ in 0..<3 {
        if cover.exists && cover.isHittable { break }
        app.scrollViews.firstMatch.swipeUp(velocity: .slow)
      }
    } else if cover.waitForExistence(timeout: 15), !cover.isHittable {
      let cards = app.descendants(matching: .any).matching(
        NSPredicate(format: "identifier BEGINSWITH 'library-shelf-card-'"))
      cards.allElementsBoundByIndex.first(where: { $0.isHittable })?.swipeLeft()
    }
    XCTAssertTrue(cover.waitForExistence(timeout: 15), "Erase the simulator app to seed all three local files")
    XCTAssertTrue(cover.wait(for: \.isHittable, toEqual: true, timeout: 45))
    let started = ProcessInfo.processInfo.systemUptime
    func checkpoint(_ name: String) {
      print("MEASURE \(format) \(name) +\(ProcessInfo.processInfo.systemUptime - started)s")
    }
    checkpoint("cover ready")
    cover.tap()
    checkpoint("tap returned")
    let viewport = readerElement(format + "-reader-viewport")
    XCTAssertTrue(viewport.waitForExistence(timeout: 60))
    checkpoint("viewport")
    XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 60))
    checkpoint("opening dismissed")
    XCTAssertTrue(tabs.waitForNonExistence(timeout: 45))
    setReaderBars(visible: true)
    print("MEASURE \(format) viewport=\(viewport.frame)")
  }

  @MainActor private func leave() {
    tapReaderControl("reader-back")
    XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 60))
  }

  @MainActor private func value(_ step: String) -> String {
    let slider = readerElement("reader-page-slider")
    XCTAssertTrue(slider.waitForExistence(timeout: 10))
    let result = slider.value as? String ?? "?"
    print("MEASURE \(step) slider=\(result) frame=\(slider.frame)")
    XCTAssertTrue(result.hasPrefix("Page "))
    return result
  }

  @MainActor private func checkPDF(_ number: Int) {
    let page = readerElement("pdf-page-image-\(number)")
    XCTAssertTrue(page.waitForExistence(timeout: 15))
    let frame = page.frame
    let window = app.windows.firstMatch.frame
    print("MEASURE PDF \(number) image=\(frame) window=\(window)")

    XCTAssertFalse(frame.isEmpty)
    XCTAssertTrue(window.contains(frame))
    XCTAssertEqual(value("PDF \(number)"), "Page \(number) of 30")
  }

  @MainActor func testPDFPortrait() {
    open("pdf")
    checkPDF(1)
    attachScreen("w12-pdf-portrait")
    tapAt(0.9, 0.5, "right")
    checkPDF(2)
    tapAt(0.12, 0.5, "left")
    checkPDF(1)
    tapAt(0.5, 0.5, "hide")
    XCTAssertTrue(readerElement("reader-back").waitForNonExistence(timeout: 8))
    XCTAssertTrue(readerElement("reader-page-slider").waitForNonExistence(timeout: 8))
    tapAt(0.5, 0.5, "show")
    XCTAssertTrue(readerElement("reader-back").waitForExistence(timeout: 8))
    XCTAssertEqual(value("PDF bars restored"), "Page 1 of 30")
    for page in [2, 3, 2, 1] {
      tapReaderControl("reader-page-preview-\(page)")
      checkPDF(page)
    }
    leave()
  }

  private struct Page: Equatable {
    let chapter: Int
    let index: Int
    let count: Int
    let label: String
  }

  @MainActor private func epubPage(_ step: String) throws -> Page {
    let page = app.descendants(matching: .any)
      .matching(NSPredicate(format: "identifier MATCHES 'epub-page-[0-9]+-[0-9]+-[0-9]+'")).firstMatch
    XCTAssertTrue(page.waitForExistence(timeout: 10))
    let numbers = page.identifier.split(separator: "-").compactMap { Int($0) }
    print("MEASURE \(step) screen=\(page.identifier) frame=\(page.frame)")
    let chapter = try XCTUnwrap(numbers.first)
    let index = try XCTUnwrap(numbers.dropFirst().first)
    let count = try XCTUnwrap(numbers.dropFirst(2).first)
    XCTAssertTrue((0..<count).contains(index))
    let label = value(step)
    // All eight uncompressed chapters have the same number of 1 KiB positions.
    // Readium maps a screen's leading edge to ceil(progression * (positions - 1)).
    let total = try XCTUnwrap(label.split(separator: " ").last.flatMap { Int($0) })
    XCTAssertEqual(total % 8, 0)
    let perChapter = total / 8
    let position = 1 + chapter * perChapter + Int(ceil(Double(index) / Double(count) * Double(perChapter - 1)))
    XCTAssertEqual(label, "Page \(position) of \(total)")
    return Page(chapter: chapter, index: index, count: count, label: label)
  }

  // Independent of the reader model. WebKit exposes off-screen paragraphs
  // too, so require a tappable paragraph inside the actual window.
  @MainActor private func visibleWatch(_ page: Page) throws -> String {
    let paragraphs = app.webViews.staticTexts.matching(
      NSPredicate(format: "label BEGINSWITH %@", "Watch \(page.chapter + 1)."))
    let window = app.windows.firstMatch.frame
    let limit = Date().addingTimeInterval(10)
    repeat {
      let visible = paragraphs.allElementsBoundByIndex.filter {
        $0.frame.intersects(window) && window.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY)) && $0.isHittable
      }
      if let paragraph = visible.min(by: { $0.frame.minY < $1.frame.minY }) {
        let marker = paragraph.label.split(separator: " ").prefix(2).joined(separator: " ")
        print("MEASURE visible \(marker) frame=\(paragraph.frame)")
        return marker
      }
      sleep(1)
    } while Date() < limit
    throw MarkerFailure.missingVisibleWatch(page.chapter + 1)
  }

  private enum MarkerFailure: Error { case missingVisibleWatch(Int) }

  @MainActor private func gesture(forward: Bool, swipe: Bool) {
    if swipe {
      let start = app.coordinate(withNormalizedOffset: .init(dx: forward ? 0.8 : 0.2, dy: 0.5))
      let end = app.coordinate(withNormalizedOffset: .init(dx: forward ? 0.2 : 0.8, dy: 0.5))
      start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
    } else {
      tapAt(forward ? 0.9 : 0.12, 0.5, forward ? "next" : "previous")
    }
  }

  @MainActor private func turn(from page: Page, forward: Bool, swipe: Bool) throws -> Page {
    gesture(forward: forward, swipe: swipe)
    let old = readerElement("epub-page-\(page.chapter)-\(page.index)-\(page.count)")
    let moved = old.waitForNonExistence(timeout: 8)
    let next = try epubPage("\(swipe ? "swipe" : "tap") forward=\(forward)")
    XCTAssertTrue(moved)
    let earlier = forward ? page : next
    let later = forward ? next : page
    if earlier.index + 1 == earlier.count {
      XCTAssertEqual(later.chapter, earlier.chapter + 1)
      XCTAssertEqual(later.index, 0)
    } else {
      XCTAssertEqual(later.chapter, earlier.chapter)
      XCTAssertEqual(later.index, earlier.index + 1)
    }
    return next
  }

  @MainActor func testEPUBTurnsAndReopen() throws {
    open("epub")
    let start = try epubPage("open")
    for swipe in [false, true] {
      let next = try turn(from: start, forward: true, swipe: swipe)
      XCTAssertEqual(try turn(from: next, forward: false, swipe: swipe), start)
      var path = [start]
      var current = start
      for _ in 0..<start.count where current.chapter == start.chapter {
        current = try turn(from: current, forward: true, swipe: swipe)
        path.append(current)
      }
      XCTAssertEqual(current.chapter, start.chapter + 1)
      for expected in path.dropLast().reversed() {
        current = try turn(from: current, forward: false, swipe: swipe)
        XCTAssertEqual(current, expected)
      }
      for forward in [true, false] {
        for index in 0..<3 {
          if index > 0 { Thread.sleep(forTimeInterval: 0.2) }
          gesture(forward: forward, swipe: swipe)
        }
        sleep(2)
        let result = try epubPage("burst swipe=\(swipe) forward=\(forward)")
        if forward { XCTAssertNotEqual(result, start) }
        else { XCTAssertEqual(result, start) }
      }
    }
    let saved = try turn(from: start, forward: true, swipe: false)
    let watch = try visibleWatch(saved)
    leave()
    open("epub", launch: false)
    XCTAssertEqual(try epubPage("reopen"), saved)
    XCTAssertEqual(try visibleWatch(saved), watch)
    XCTAssertEqual(try turn(from: saved, forward: false, swipe: false), start)
    leave()
  }

  @MainActor func testEPUBReopenAndLeaveUntouched() throws {
    open("epub")
    let start = try epubPage("before untouched reopen")
    let saved = try turn(from: start, forward: true, swipe: false)
    let watch = try visibleWatch(saved)
    leave()
    for attempt in 1...2 {
      open("epub", launch: false)
      XCTAssertEqual(try epubPage("untouched reopen \(attempt)"), saved)
      XCTAssertEqual(try visibleWatch(saved), watch)
      if attempt == 2 {
        XCTAssertEqual(try turn(from: saved, forward: false, swipe: false), start)
      }
      leave()
    }
  }

  @MainActor func testEPUBOrder() throws {
    open("epub")
    setReaderBars(visible: false)
    setReaderBars(visible: true)
    let page = try epubPage("order")
    let title = readerElement("epub-page-\(page.chapter)-\(page.index)-\(page.count)")
    XCTAssertTrue(title.label.contains("Harbour Lights") && title.label.contains("Chapter \(page.chapter + 1)"),
      "Expected a combined book title and chapter, got \(title.label)")
    for id in ["reader-back", "reader-settings", "reader-contents"] {
      XCTAssertTrue(readerElement(id).wait(for: \.isHittable, toEqual: true, timeout: 45), id)
    }
    let elements = readerElement("epub-reader-viewport").descendants(matching: .any)
      .allElementsBoundByAccessibilityElement
    let expected = ["reader-back", "reader-title", "reader-settings", "reader-contents"]
    var encountered: [String] = []
    var foundPage = false
    var foundSlider = false
    for element in elements {
      let id = element.identifier.hasPrefix("epub-page-") ? "reader-title" : element.identifier
      if expected.contains(id) { encountered.append(id) }
      if id == "reader-page-slider" { foundSlider = true }
      if id == "epub-reader-surface" || element.elementType == .webView
        || (element.elementType == .staticText && element.label.hasPrefix("Watch ")) {
        // Bars-first ordering through accessibilitySortPriority made the bar buttons unhittable on the
        // simulator (slice 74), so the reader keeps the old order: the page, then the bars. Log where it is.
        if !foundPage { print("MEASURE AX page reached after \(encountered)") }
        foundPage = true
      }
      print("MEASURE AX \(element.elementType.rawValue) id=\(id) frame=\(element.frame)")
      if foundPage && foundSlider { break }
    }
    XCTAssertTrue(foundPage && foundSlider)
    XCTAssertEqual(encountered, expected)
    tapReaderControl("reader-contents")
    tapReaderControl(ReaderWalkBook.epub.dockClose)
    setReaderBars(visible: true)
    leave()
  }

  #if os(iOS)
  @MainActor private func checkBarBounds(_ overlay: XCUIElement, action: String) {
    XCTAssertTrue(overlay.waitForExistence(timeout: 10))
    for id in ["reader-back", action] {
      let button = readerElement(id)
      XCTAssertTrue(button.wait(for: \.isHittable, toEqual: true, timeout: 45), id)
      let center = CGPoint(x: button.frame.midX, y: button.frame.midY)
      XCTAssertTrue(overlay.frame.contains(center), "\(id) at \(center) outside bars \(overlay.frame)")
    }
  }

  @MainActor func testPDFLandscapeControls() {
    defer { XCUIDevice.shared.orientation = .portrait }
    open("pdf")
    checkPDF(1)
    for orientation in [UIDeviceOrientation.landscapeLeft, .portrait] {
      XCUIDevice.shared.orientation = orientation
      let window = app.windows.firstMatch
      let landscape = orientation == .landscapeLeft
      let deadline = Date().addingTimeInterval(10)
      while (window.frame.width > window.frame.height) != landscape && Date() < deadline {
        Thread.sleep(forTimeInterval: 0.1)
      }
      XCTAssertEqual(window.frame.width > window.frame.height, landscape)
      setReaderBars(visible: true)
      let overlay = readerElement("pdf-reader-viewport").descendants(matching: .other)
        .containing(.any, identifier: "reader-back")
        .containing(.any, identifier: "reader-page-slider").firstMatch
      checkBarBounds(overlay, action: "reader-next-page")
      tapReaderControl("reader-next-page")
      checkPDF(2)
      checkBarBounds(overlay, action: "reader-previous-page")
      tapReaderControl("reader-previous-page")
      checkPDF(1)
    }
    leave()
  }

  @MainActor func testLandscapeSettings() {
    defer { XCUIDevice.shared.orientation = .portrait }
    var failures: [String] = []
    for book in [ReaderWalkBook.epub, .comic] {
      open(book.rawValue, launch: book == .epub)
      let window = app.windows.firstMatch
      XCTAssertLessThan(window.frame.width, window.frame.height)
      XCUIDevice.shared.orientation = .landscapeLeft
      sleep(2)
      let back = readerElement("reader-back")
      if !back.exists { tapAt(0.5, 0.5, "show landscape bars") }
      XCTAssertTrue(back.waitForExistence(timeout: 10))
      let settings = readerElement("reader-settings")
      // Comics has no overlay identifier. Find the existing chrome group
      // containing both bars inside the viewport.
      let overlay = book == .epub ? readerElement("epub-reader-overlay")
        : readerElement(book.viewport).descendants(matching: .other)
            .containing(.any, identifier: "reader-back")
            .containing(.any, identifier: "reader-pages").firstMatch
      XCTAssertTrue(settings.waitForExistence(timeout: 10))
      let hasOverlay = overlay.waitForExistence(timeout: 10)
      let frame = hasOverlay ? String(describing: overlay.frame) : "missing"
      print("MEASURE \(book.rawValue) landscape reader-settings=\(settings.frame) reader-back=\(back.frame) overlay=\(frame) window=\(window.frame)")
      attachScreen("w12-\(book.rawValue)-landscape-bars")
      XCTAssertGreaterThan(window.frame.width, window.frame.height)
      // Collect both rotations even if the known landscape hit test fails
      // in the first reader. Fail the case after returning to portrait.
      if !hasOverlay { failures.append("\(book.rawValue) overlay missing") }
      if !back.wait(for: \.isHittable, toEqual: true, timeout: 45) {
        failures.append("\(book.rawValue) Back covered")
      }
      if settings.wait(for: \.isHittable, toEqual: true, timeout: 45) {
        if hasOverlay { checkBarBounds(overlay, action: "reader-settings") }
        tapReaderControl("reader-settings")
        let close = readerElement(book.settingsClose)
        XCTAssertTrue(close.wait(for: \.isHittable, toEqual: true, timeout: 45))
        tapReaderControl(book.settingsClose)
        XCTAssertTrue(close.waitForNonExistence(timeout: 45))
      } else {
        failures.append("\(book.rawValue) Settings covered")
      }
      XCUIDevice.shared.orientation = .portrait
      sleep(2)
      XCTAssertLessThan(window.frame.width, window.frame.height)
      setReaderBars(visible: true)
      checkBarBounds(overlay, action: "reader-settings")
      leave()
    }
    XCTAssertTrue(failures.isEmpty, failures.joined(separator: ", "))
  }
  #endif
}
#endif
