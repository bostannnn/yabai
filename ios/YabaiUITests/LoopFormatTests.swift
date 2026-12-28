#if targetEnvironment(simulator)
import UIKit
import XCTest

// Run after the library setup tests, with the offline fixtures in the local Files root.
extension LoopAcceptanceTests {
  @MainActor func test8BrokenArchive() {
    launch()
    chooseFixture("Damaged")
    XCTAssertTrue(element("Can’t read this file").waitForExistence(timeout: 25))
    XCTAssertTrue(button("Choose another").wait(for: \.isHittable, toEqual: true, timeout: 10))
    RunLoop.current.run(until: Date().addingTimeInterval(0.65))
    attachScreen("broken")
    open("Choose another")
    XCTAssertTrue(button("Cancel").waitForExistence(timeout: 20))
    button("Cancel").tap()
    XCTAssertTrue(element("More options").waitForExistence(timeout: 15))
    XCTAssertFalse(element("Choose another").exists)
  }

  @MainActor func test8ComicCBZ() { checkArchive("Tidal Atlas", tag: "cbz") }
  @MainActor func test8ComicCBR() { checkArchive("Moon Atlas", tag: "cbr") }

  @MainActor func test8ComicDirectionAndZoom() {
    launch()
    chooseFixture("Tidal Atlas")
    // A previous walkthrough may have advanced the same imported archive.
    // The direction and zoom checks must preserve the page we actually opened.
    let slider = app.descendants(matching: .any)["reader-page-slider"].firstMatch
    XCTAssertTrue(slider.waitForExistence(timeout: 35))
    XCTAssertTrue(element("Added to Local").waitForNonExistence(timeout: 15))
    guard let page = (1...4).first(where: { readingPosition($0).exists }) else {
      return XCTFail("No current page in the four-page Tidal Atlas fixture")
    }
    open("Reading settings")
    open("Right to left")
    attachScreen("comic-settings")
    open("Done")
    XCTAssertTrue(readingPosition(page).waitForExistence(timeout: 10))
    attachScreen("comic-rtl")
    let center = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
    center.doubleTap()
    center.press(forDuration: 0.2, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.68, dy: 0.62)))
    XCTAssertTrue(readerElement("reader-whole-page").waitForExistence(timeout: 10))
    attachScreen("comic-zoom")
    center.doubleTap()
    XCTAssertTrue(readingPosition(page).waitForExistence(timeout: 10))
    XCTAssertTrue(readerElement("reader-whole-page").waitForNonExistence(timeout: 10))
    attachScreen("comic-reset")
    open("Reading settings")
    open("Left to right")
    open("Done")
    open("Back to library")
    XCTAssertTrue(element("More options").waitForExistence(timeout: 15))
  }

  @MainActor func test8EndnoteAndReturn() {
    launch()
    chooseFixture("Tide Log")
    XCTAssertTrue(element("The soundings").waitForExistence(timeout: 40))
    XCTAssertTrue(element("Added to Local").waitForNonExistence(timeout: 15))
    assertFirstChapterRendered()
    let link = app.descendants(matching: .link).matching(
      NSPredicate(format: "label CONTAINS %@", "Tide table")
    ).firstMatch
    attachScreen("soundings-start")
    XCTAssertTrue(link.waitForExistence(timeout: 8))
    // In Scroll the book can reopen further down the chapter.
    if !link.isHittable {
      for _ in 0..<4 where !link.isHittable { app.swipeDown() }
      Thread.sleep(forTimeInterval: 2)
    }
    link.tap()
    if !element("Go to note").waitForExistence(timeout: 4) {
      // After a long glide the web view can still report the link's old place. The tap then
      // lands beside it and shows the bars; the second one reads the new place.
      setReaderBars(visible: false)
      link.tap()
    }
    XCTAssertTrue(element("Go to note").waitForExistence(timeout: 8))
    attachScreen("footnote")
    open("Go to note")
    let back = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Back to page")).firstMatch
    // Scroll loads the notes' chapter and its neighbours before it reports the new place.
    XCTAssertTrue(back.waitForExistence(timeout: 20))
    Thread.sleep(forTimeInterval: 8)
    XCTAssertTrue(back.isHittable)
    attachScreen("endnote")
    back.tap()
    XCTAssertTrue(back.waitForNonExistence(timeout: 4))
    XCTAssertTrue(link.waitForExistence(timeout: 10))
    attachScreen("note-return")
  }

  @MainActor func test8ScrollingAndSelection() {
    launch()
    chooseFixture("Tide Log")
    XCTAssertTrue(element("The soundings").waitForExistence(timeout: 40))
    XCTAssertTrue(element("Added to Local").waitForNonExistence(timeout: 15))
    XCTAssertTrue(element("Finding your page…").waitForNonExistence(timeout: 35))
    let settings = app.buttons["reader-settings"].firstMatch
    let overlay = app.descendants(matching: .any)["reader-opening"].firstMatch
    XCTAssertTrue(overlay.waitForNonExistence(timeout: 20))
    // A book left in Scroll opens without its bars.
    setReaderBars(visible: true)
    XCTAssertTrue(settings.wait(for: \.isHittable, toEqual: true, timeout: 15))
    assertFirstChapterRendered()
    attachScreen("soundings")
    settings.tap()
    open("Layout")
    let scroll = button("Scroll")
    XCTAssertTrue(scroll.wait(for: \.isHittable, toEqual: true, timeout: 10))
    scroll.tap()
    XCTAssertTrue(scroll.wait(for: \.isSelected, toEqual: true, timeout: 12))
    attachScreen("epub-layout")
    open("Done")
    XCTAssertTrue(readerElement("epub-scroll-0").waitForExistence(timeout: 20))
    assertFirstChapterRendered()
    let start = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.68))
    start.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.35)),
                withVelocity: .fast, thenHoldForDuration: 0.2)
    assertFirstChapterRendered()
    attachScreen("scroll")
    // A second long press can dismiss the native Copy bubble while the selection remains active.
    let target = button("To")
    for y in [0.35, 0.48, 0.56] {
      let word = app.coordinate(withNormalizedOffset: .init(dx: 0.42, dy: y))
      word.press(forDuration: 1.1)
      if target.waitForExistence(timeout: 5) { break }
    }
    XCTAssertTrue(target.wait(for: \.isHittable, toEqual: true, timeout: 5))
    let copy = element("Copy")
    if copy.waitForExistence(timeout: 3) {
      XCTAssertFalse(copy.frame.intersects(target.frame), "Copy must leave the language picker reachable")
    }
    attachScreen("selection")
    target.tap()
    XCTAssertTrue(element("Translate into").waitForExistence(timeout: 8))
    attachScreen("language")
  }

  @MainActor private func checkArchive(_ title: String, tag: String) {
    launch()
    chooseFixture(title)
    let pages = element("Pages")
    guard pages.waitForExistence(timeout: 35) else {
      attachScreen(tag + "-opening")
      return XCTFail("The archive did not reach the comics reader")
    }
    XCTAssertTrue(readingPosition(1).waitForExistence(timeout: 12))
    XCTAssertTrue(element("Added to Local").waitForNonExistence(timeout: 15))
    attachScreen(tag)
    pages.tap()
    let second = element("Go to page 2")
    guard second.waitForExistence(timeout: 12) else {
      attachScreen(tag + "-missing-pages")
      return XCTFail("No second page in the comic page picker")
    }
    attachScreen(tag + "-pages")
    XCTAssertTrue(readerElement("comic-pages-panel-close").isHittable)
    XCTAssertTrue(readerElement("comic-pages-current").exists)
    XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == 'Close'")).count, 1)
    second.tap()
    XCTAssertTrue(readingPosition(2).waitForExistence(timeout: 12))
    attachScreen(tag + "-second")
    open("Back to library")
    XCTAssertTrue(element("More options").waitForExistence(timeout: 15))
  }

  // The web accessibility tree can publish the title before the first frame paints.
  // Island Hours has text in this region, below the toolbar, on either paper.
  @MainActor private func assertFirstChapterRendered() {
    let height = app.frame.height
    for _ in 0..<12 {
      if let image = XCUIScreen.main.screenshot().image.cgImage {
        let scale = CGFloat(image.height) / height
        let band = CGRect(x: 0, y: 126 * scale, width: CGFloat(image.width), height: 160 * scale)
        if let page = image.cropping(to: band),
           let sample = CGContext(data: nil, width: 360, height: 160, bitsPerComponent: 8,
             bytesPerRow: 360, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0) {
          sample.draw(page, in: CGRect(x: 0, y: 0, width: 360, height: 160))
          if let bytes = sample.data?.assumingMemoryBound(to: UInt8.self) {
            let pixels = UnsafeBufferPointer(start: bytes, count: 360 * 160)
            let background = Int(pixels[0])
            if pixels.lazy.filter({ abs(Int($0) - background) > 65 }).prefix(100).count == 100 {
              return
            }
          }
        }
      }
      RunLoop.current.run(until: Date().addingTimeInterval(0.5))
    }
    attachScreen("missing-chapter")
    XCTFail("No visible chapter text below the reader controls")
  }

  @MainActor func test8ReflowableBook() {
    launch()
    chooseFixture("Island Hours")
    checkReflowableReader()
  }

  /// Requires the previous session to have stopped on the first chapter of Island Hours.
  @MainActor func test8ResumedReflowableBook() {
    launch(returnToLibrary: false)
    checkReflowableReader()
  }

  @MainActor private func checkReflowableReader() {
    let contents = element("Table of contents")
    guard contents.waitForExistence(timeout: 45) else {
      attachScreen("epub-opening")
      return XCTFail("The EPUB did not reach the text reader")
    }
    XCTAssertTrue(element("Early ferry").waitForExistence(timeout: 20))
    XCTAssertTrue(element("Added to Local").waitForNonExistence(timeout: 15))
    let finding = element("Finding your page…")
    if !finding.waitForNonExistence(timeout: 15) {
      // Preserve evidence of a slow opening. Pagination allows 30s for the first WebKit measurement.
      attachScreen("epub-slow")
      XCTAssertTrue(finding.waitForNonExistence(timeout: 15))
    }
    // A cover or recovery panel can also contain high-contrast pixels.
    let overlay = app.descendants(matching: .any)["reader-opening"].firstMatch
    guard overlay.waitForNonExistence(timeout: 10), !button("Try again").exists, contents.isHittable else {
      attachScreen("epub-obscured")
      return XCTFail("Opening or recovery still covers the first chapter")
    }
    assertFirstChapterRendered()
    attachScreen("epub")
    let center = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
    center.tap()
    XCTAssertTrue(contents.waitForNonExistence(timeout: 8))
    attachScreen("epub-immersive")
    center.tap()
    XCTAssertTrue(contents.waitForExistence(timeout: 8))
    contents.tap()
    XCTAssertTrue(element("Late crossing").waitForExistence(timeout: 10))
    attachScreen("epub-contents")
    XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == 'Close'")).count, 1)
    open("Late crossing")
    XCTAssertTrue(element("Contents").waitForNonExistence(timeout: 12))
    XCTAssertTrue(element("Late crossing").waitForExistence(timeout: 15))
    assertLastPageStaysOpen()
    attachScreen("epub-last")
    app.coordinate(withNormalizedOffset: .init(dx: 0.8, dy: 0.6))
      .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.2, dy: 0.6)))
    XCTAssertTrue(element("Your rating").waitForExistence(timeout: 10))
    attachScreen("epub-finished")
    app.buttons["Close"].firstMatch.tap()
    XCTAssertTrue(element("Your rating").waitForNonExistence(timeout: 8))
    app.coordinate(withNormalizedOffset: .init(dx: 0.95, dy: 0.6)).tap()
    XCTAssertTrue(element("Your rating").waitForExistence(timeout: 10))
    open("Back to library")
    XCTAssertTrue(element("More options").waitForExistence(timeout: 15))
  }

  /// In Scroll a pull up from the end of the strip is the turn after the last page.
  @MainActor func test8ScrollPastTheEnd() {
    launch()
    chooseFixture("Island Hours")
    // A finished book opens on its last page, so the walk picks its own place.
    XCTAssertTrue(readerElement("epub-reader-viewport").waitForExistence(timeout: 45))
    XCTAssertTrue(element("Added to Local").waitForNonExistence(timeout: 15))
    XCTAssertTrue(app.descendants(matching: .any)["reader-opening"].firstMatch.waitForNonExistence(timeout: 30))
    setReaderBars(visible: true)
    app.buttons["reader-settings"].firstMatch.tap()
    open("Layout")
    open("Scroll")
    XCTAssertTrue(button("Scroll").wait(for: \.isSelected, toEqual: true, timeout: 12))
    open("Done")
    setReaderBars(visible: true)
    open("Table of contents")
    open("Early ferry")
    XCTAssertTrue(element("Contents").waitForNonExistence(timeout: 12))
    XCTAssertTrue(readerElement("epub-scroll-0").waitForExistence(timeout: 20))
    // One pull at a time: the pull that reaches the end leaves the last lines open.
    for _ in 0..<12 where !app.buttons["epub-finish"].firstMatch.exists {
      pullUp()
      setReaderBars(visible: true)
    }
    assertLastPageStaysOpen()
    attachScreen("scroll-last")
    pullUp()
    XCTAssertTrue(element("Your rating").waitForExistence(timeout: 10))
    attachScreen("scroll-finished")
    open("Back to library")
    XCTAssertTrue(element("More options").waitForExistence(timeout: 15))
  }

  /// The last page of a comic stays open too: Finished opens with the swipe, tap or pull after it.
  @MainActor func test8ComicEndsOnTheNextTurn() {
    launch()
    chooseFixture("Tidal Atlas")
    XCTAssertTrue(readerElement("reader-page-slider").waitForExistence(timeout: 35))
    XCTAssertTrue(element("Added to Local").waitForNonExistence(timeout: 15))
    readComic(as: "Paged")
    openComicPage(3)
    swipeOn()
    assertLastComicPageStaysOpen()
    attachScreen("comic-last")
    swipeOn()
    XCTAssertTrue(element("Your rating").waitForExistence(timeout: 10))
    attachScreen("comic-finished")
    app.buttons["Close"].firstMatch.tap()
    XCTAssertTrue(element("Your rating").waitForNonExistence(timeout: 8))
    app.coordinate(withNormalizedOffset: .init(dx: 0.95, dy: 0.5)).tap()
    XCTAssertTrue(element("Your rating").waitForExistence(timeout: 10))
    app.buttons["Close"].firstMatch.tap()
    XCTAssertTrue(element("Your rating").waitForNonExistence(timeout: 8))

    readComic(as: "Scroll")
    openComicPage(2)
    for _ in 0..<8 where !readingPosition(4).exists {
      pullUp()
      setReaderBars(visible: true)
    }
    assertLastComicPageStaysOpen()
    attachScreen("comic-strip-last")
    for _ in 0..<2 {
      pullUp()
      XCTAssertTrue(element("Your rating").waitForExistence(timeout: 10))
      app.buttons["Close"].firstMatch.tap()
      XCTAssertTrue(element("Your rating").waitForNonExistence(timeout: 8))
    }
    // The saved place is the strip's end, not somewhere past it.
    open("Back to library")
    chooseFixture("Tidal Atlas")
    XCTAssertTrue(readerElement("reader-page-slider").waitForExistence(timeout: 35))
    XCTAssertTrue(element("Added to Local").waitForNonExistence(timeout: 15))
    assertLastComicPageStaysOpen()
    attachScreen("comic-strip-reopened")
    readComic(as: "Paged")
    open("Back to library")
    XCTAssertTrue(element("More options").waitForExistence(timeout: 15))
  }

  @MainActor private func readComic(as mode: String) {
    setReaderBars(visible: true)
    open("Reading settings")
    open(mode)
    open("Done")
  }

  @MainActor private func openComicPage(_ page: Int) {
    setReaderBars(visible: true)
    open("Pages")
    open("Go to page \(page)")
    XCTAssertTrue(readingPosition(page).waitForExistence(timeout: 12))
  }

  @MainActor private func swipeOn() {
    app.coordinate(withNormalizedOffset: .init(dx: 0.8, dy: 0.5))
      .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.2, dy: 0.5)))
  }

  @MainActor private func assertLastComicPageStaysOpen() {
    setReaderBars(visible: true)
    XCTAssertTrue(readingPosition(4).waitForExistence(timeout: 12))
    XCTAssertTrue(readerElement("comic-finish").waitForExistence(timeout: 12))
    Thread.sleep(forTimeInterval: 2)
    XCTAssertFalse(element("Your rating").exists)
  }

  @MainActor private func assertLastPageStaysOpen() {
    setReaderBars(visible: true)
    XCTAssertTrue(app.buttons["epub-finish"].firstMatch.waitForExistence(timeout: 15))
    Thread.sleep(forTimeInterval: 2)
    XCTAssertFalse(element("Your rating").exists)
  }

  @MainActor private func pullUp() {
    app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.7))
      .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.35)),
             withVelocity: .fast, thenHoldForDuration: 0.1)
    Thread.sleep(forTimeInterval: 1)
  }

  /// A fresh catalog for each test, reused across both launches of the app.
  @MainActor func testLoopColdReaderRestore() throws {
    let device = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? ""
    try XCTSkipUnless(device.hasPrefix("Loop QA Catalog ") && UIDevice.current.userInterfaceIdiom == .phone)
    app.launchEnvironment = ["YABAI_JOURNAL_ID": UUID().uuidString]
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-YabaiSeedSyntheticLibrary", "16"]
    defer { app.launchEnvironment = [:]; app.launchArguments = [] }
    let ready = XCTDarwinNotificationExpectation(notificationName: "com.example.unifiedreader.syntheticLibraryReady")
    app.launch()
    wait(for: [ready], timeout: 60)
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 20))
    tapReaderControl("library-pile")
    let viewport = readerElement("comic-reader-viewport")
    let opening = readerElement("reader-opening")
    let slider = readerElement("reader-page-slider")
    XCTAssertTrue(viewport.waitForExistence(timeout: 30))
    XCTAssertTrue(opening.waitForNonExistence(timeout: 30))
    setReaderBars(visible: true)
    XCTAssertTrue(slider.waitForExistence(timeout: 10))
    XCTAssertEqual(slider.value as? String, "Page 12 of 40")
    slider.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: 0.5))
      .press(forDuration: 0.15, thenDragTo: slider.coordinate(withNormalizedOffset: .init(dx: 0.6, dy: 0.5)))
    let changed = NSPredicate(format: "value BEGINSWITH 'Page ' AND value != 'Page 12 of 40'")
    let advanced = XCTNSPredicateExpectation(predicate: changed, object: slider)
    wait(for: [advanced], timeout: 10)
    RunLoop.current.run(until: Date().addingTimeInterval(1))
    let page = try XCTUnwrap(slider.value as? String)
    attachScreen("before-relaunch")
    XCUIDevice.shared.press(.home)
    XCTAssertTrue(app.wait(for: .runningBackground, timeout: 15))
    app.terminate()
    let start = ProcessInfo.processInfo.systemUptime
    app.launch()
    XCTAssertTrue(viewport.waitForExistence(timeout: 45))
    XCTAssertTrue(opening.waitForNonExistence(timeout: 30))
    mark("Cold relaunch through comic opening in \(ProcessInfo.processInfo.systemUptime - start)s")
    setReaderBars(visible: true)
    XCTAssertTrue(slider.waitForExistence(timeout: 10))
    XCTAssertEqual(slider.value as? String, page)
    attachScreen("after-relaunch")
    tapReaderControl("reader-back")
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 15))
  }

  /// With "Follow device" the bars over a PDF change with the phone, though its canvas and the clock don't.
  @MainActor func testLoopReaderFollowsTheDevice() throws {
    let device = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? ""
    try XCTSkipUnless(device.hasPrefix("Loop QA Catalog ") && UIDevice.current.userInterfaceIdiom == .phone)
    let before = XCUIDevice.shared.appearance
    defer { XCUIDevice.shared.appearance = before }
    XCUIDevice.shared.appearance = .light
    app.launchEnvironment = ["YABAI_JOURNAL_ID": UUID().uuidString]
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-YabaiSeedSyntheticLibrary", "16"]
    defer { app.launchEnvironment = [:]; app.launchArguments = [] }
    let ready = XCTDarwinNotificationExpectation(notificationName: "com.example.unifiedreader.syntheticLibraryReady")
    app.launch()
    wait(for: [ready], timeout: 60)
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 20))
    foldLibraryList()
    let book = gridBook("Channel Markers")
    XCTAssertTrue(book.waitForExistence(timeout: 10))
    book.tap()
    XCTAssertTrue(readerElement("pdf-reader-viewport").waitForExistence(timeout: 30))
    XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 30))
    setReaderBars(visible: true)
    for (step, look) in [XCUIDevice.Appearance.light, .dark, .light].enumerated() {
      XCUIDevice.shared.appearance = look
      let wanted = look == .light
      let turned = NSPredicate { [weak self] _, _ in
        MainActor.assumeIsolated { (self?.readerBarBrightness() ?? 0.5) > 0.5 } == wanted
      }
      let result = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: turned, object: nil)], timeout: 8)
      attachScreen("reader-\(step)-\(wanted ? "light" : "dark")")
      XCTAssertEqual(result, .completed, "step \(step): bar brightness \(readerBarBrightness())")
    }
    tapReaderControl("reader-back")
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 15))
  }

  /// The mean brightness (0 to 1) of the strip that holds the reader's page slider.
  @MainActor private func readerBarBrightness() -> Double {
    guard let image = readerElement("reader-page-slider").screenshot().image.cgImage,
      let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 1,
                              space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
    else { return 0.5 }
    context.interpolationQuality = .medium
    context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    guard let data = context.data else { return 0.5 }
    return Double(data.load(as: UInt8.self)) / 255
  }
}
#endif
