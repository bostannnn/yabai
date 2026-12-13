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
      app.launchArguments = ["-YabaiSeedSyntheticLibrary", "20000"]
      app.launch()
    }
    let tabs = app.tabBars.firstMatch
    XCTAssertTrue(tabs.waitForExistence(timeout: 120))
    let item = format == "pdf" ? "document-ec275520" : "document-f60b1a8c"
    var cover = readerElement("library-shelf-card-" + item)
    if format == "pdf", !cover.waitForExistence(timeout: 5) {
      // On repeat runs, returning to page 1 leaves a real PAGE bookmark.
      // The library moves "Just started" books out of the In progress strip.
      cover = readerElement("library-grid-card-" + item)
      for _ in 0..<3 {
        if cover.exists && cover.isHittable { break }
        app.scrollViews.firstMatch.swipeUp(velocity: .slow)
      }
    } else if cover.waitForExistence(timeout: 15), !cover.isHittable {
      readerElement("library-shelf-card-comic-bceb809c").swipeLeft()
    }
    XCTAssertTrue(cover.waitForExistence(timeout: 15), "Erase the simulator app to seed all three local files")
    XCTAssertTrue(cover.wait(for: \.isHittable, toEqual: true, timeout: 45))
    cover.tap()
    let viewport = readerElement(format + "-reader-viewport")
    XCTAssertTrue(viewport.waitForExistence(timeout: 60))
    XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 60))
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
    leave()
    open("epub", launch: false)
    XCTAssertEqual(try epubPage("reopen"), saved)
    XCTAssertEqual(try turn(from: saved, forward: false, swipe: false), start)
    leave()
  }

  @MainActor func testEPUBOrder() throws {
    open("epub")
    _ = try epubPage("order")
    let elements = readerElement("epub-reader-viewport").descendants(matching: .any)
      .allElementsBoundByAccessibilityElement
    let expected = ["reader-back", "reader-title", "reader-settings", "reader-contents"]
    var encountered: [String] = []
    var foundPage = false
    for element in elements {
      let id = element.identifier
      if !foundPage || id == "reader-page-slider" {
        print("MEASURE AX \(element.elementType.rawValue) id=\(id) frame=\(element.frame)")
      }
      if expected.contains(id) { encountered.append(id) }
      if id == "reader-page-slider" {
        XCTAssertTrue(foundPage, "Slider before the accessible page")
        XCTAssertEqual(encountered, expected)
        leave()
        return
      }
      if foundPage { continue }
      if id == "epub-reader-surface" || element.elementType == .webView || id.hasPrefix("epub-page-")
        || (element.elementType == .staticText && id != "reader-title") {
        XCTAssertEqual(encountered, expected)
        foundPage = true
      }
    }
    XCTFail("No slider after \(encountered), found page=\(foundPage)")
  }
}
#endif
