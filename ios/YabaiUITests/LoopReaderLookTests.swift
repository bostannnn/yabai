#if targetEnvironment(simulator)
import XCTest

/// Photographs the comics and PDF readers beside Loop and Android; the names of the pictures are theirs.
/// Needs Star Courier #2.cbz (ten pages), Port Meridian #1.cbz (46 pages), Paper Cranes.pdf and Quiet Tides.epub in On My iPhone.
/// `TEST_RUNNER_LOOP_THEME=Paper` walks in that theme. During a held slider it logs "hold", for a picture from outside.
extension LoopAcceptanceTests {
  @MainActor func testReaderLookComic() {
    begin("Star Courier #2")
    // A walk that stopped half way leaves the comic in Scroll.
    tapReaderControl("reader-settings")
    open("Paged")
    closeSettings()
    readerElement("reader-page-preview-2").tap()
    settle(1.2)
    attachScreen("cbz" + suffix)
    showPages("picker" + suffix)
    tapReaderControl("reader-settings")
    settle(1)
    attachScreen("comicprefs" + suffix)
    open("Display")
    settle(0.8)
    attachScreen("comicdisplay" + suffix)
    open("Reading")
    open("Right to left")
    closeSettings()
    attachScreen("rtl" + suffix)
    tapReaderControl("reader-settings")
    open("Left to right")
    open("Scroll")
    settle(0.8)
    attachScreen("comicprefsscroll" + suffix)
    closeSettings()
    setReaderBars(visible: true)
    settle(1)
    attachScreen("cbr" + suffix)
    // The strip is a native scroll view: the bars must still be what a touch finds.
    for control in ["reader-back", "reader-settings", "reader-pages"] { XCTAssertTrue(readerElement(control).isHittable, control) }
    tapReaderControl("reader-settings")
    open("Paged")
    closeSettings()
    zoom("comicpage", "czoomed", "czoomedbars")
    betweenTheButtons()
    slide("comic")
    onItsSide("comic", settings: true)
    leave()
  }

  @MainActor func testReaderLookPDF() {
    begin("Paper Cranes")
    settle(1)
    attachScreen("pdf" + suffix)
    zoom("pdfpage", "zoomed", "zoomedbars")
    if readerElement("reader-pages").exists { showPages("pdfpicker" + suffix) }
    betweenTheButtons()
    slide("pdf")
    onItsSide("pdf", settings: false)
    leave()
  }

  @MainActor func testReaderLookLongComic() {
    begin("Port Meridian #1")
    readerElement("reader-page-slider").coordinate(withNormalizedOffset: .init(dx: 0.36, dy: 0.5)).tap()
    settle(2)
    attachScreen("long" + suffix)
    showPages("longpicker" + suffix)
    onItsSide("long", settings: false)
    leave()
  }

  /// A book uses the same controls; its look must not change with them.
  @MainActor func testReaderLookBook() {
    begin("Quiet Tides")
    attachScreen("epub" + suffix)
    tapReaderControl("reader-contents")
    settle(1.2)
    attachScreen("epubcontents" + suffix)
    app.buttons.matching(NSPredicate(format: "identifier == 'epub-toc-sheet-close'")).firstMatch.tap()
    settle(1)
    tapReaderControl("reader-settings")
    settle(1.2)
    attachScreen("epubprefs" + suffix)
  }

  private var theme: String { ProcessInfo.processInfo.environment["LOOP_THEME"] ?? "Graphite" }
  private var suffix: String { "-phone-" + theme.lowercased() }
  private func settle(_ seconds: Double) { RunLoop.current.run(until: Date().addingTimeInterval(seconds)) }

  /// After a cold start the system's tab buttons can lack their identifiers.
  @MainActor private func tab(_ id: String, _ label: String) -> XCUIElement {
    app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", "loop-dock-" + id, label)).firstMatch
  }

  @MainActor private func begin(_ title: String) {
    launch()
    let dock = tab("settings", "Settings")
    for _ in 0..<30 where !(dock.exists || button("Not now").exists) { settle(1) }
    if button("Not now").exists {
      open("Not now")
      settle(2)
    }
    XCTAssertTrue(dock.waitForExistence(timeout: 30))
    dock.tap()
    open("Theme")
    let choice = element(theme)
    for _ in 0..<6 where !(choice.exists && choice.isHittable) { app.swipeUp(velocity: .slow) }
    choice.tap()
    settle(0.5)
    backOrClose()
    tab("library", "Library").tap()
    // The shelf shows the series; the file's name also has the issue.
    let shelfTitle = title.components(separatedBy: " #")[0]
    let card = element("Continue, " + shelfTitle)
    if card.waitForExistence(timeout: 3) { card.tap() }
    else if gridBook(shelfTitle).exists { gridBook(shelfTitle).tap() }
    else { chooseFixture(title) }
    XCTAssertTrue(readerElement("reader-page-slider").waitForExistence(timeout: 60))
    XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 60))
    _ = element("Added to Local").waitForNonExistence(timeout: 15)
    readerElement("reader-page-slider").coordinate(withNormalizedOffset: .init(dx: 0.2, dy: 0.5)).tap()
    settle(1.5)
  }

  @MainActor private func showPages(_ name: String) {
    tapReaderControl("reader-pages")
    settle(1.6)
    attachScreen(name)
    app.buttons.matching(NSPredicate(format: "identifier ENDSWITH 'pages-panel-close'")).firstMatch.tap()
    settle(0.8)
  }

  @MainActor private func closeSettings() {
    app.buttons.matching(NSPredicate(format: "identifier ENDSWITH 'preferences-sheet-close'")).firstMatch.tap()
    settle(1.2)
  }

  @MainActor private func zoom(_ page: String, _ zoomed: String, _ bars: String) {
    setReaderBars(visible: false)
    settle(0.6)
    attachScreen(page + suffix)
    let middle = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
    middle.doubleTap()
    settle(1)
    middle.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.66, dy: 0.4)))
    settle(1)
    attachScreen(zoomed + suffix)
    middle.tap()
    settle(1)
    attachScreen(bars + suffix)
    let whole = readerElement("reader-whole-page")
    if whole.exists { whole.tap() } else { middle.doubleTap() }
    settle(1)
    XCTAssertFalse(whole.exists)
    setReaderBars(visible: true)
  }

  /// A tap on the bars that misses their buttons may neither turn the page nor hide them.
  @MainActor private func betweenTheButtons() {
    let slider = readerElement("reader-page-slider"), before = slider.value as? String
    let bar = slider.frame
    for point in [CGPoint(x: 20, y: bar.midY), CGPoint(x: app.frame.width - 20, y: bar.midY),
                  CGPoint(x: app.frame.width / 2, y: readerElement("reader-back").frame.maxY + 3)] {
      app.coordinate(withNormalizedOffset: .zero).withOffset(.init(dx: point.x, dy: point.y)).tap()
      settle(0.7)
      mark("bar tap \(Int(point.x)),\(Int(point.y)): \(slider.exists ? slider.value as? String ?? "?" : "bars gone")")
      if !slider.exists { setReaderBars(visible: true) }
    }
    mark("bar taps before: \(before ?? "?")")
  }

  @MainActor private func slide(_ kind: String) {
    let slider = readerElement("reader-page-slider")
    mark("hold \(kind)scrub\(suffix)")
    slider.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: 0.5)).press(
      forDuration: 0.1, thenDragTo: slider.coordinate(withNormalizedOffset: .init(dx: 0.62, dy: 0.5)),
      withVelocity: .slow, thenHoldForDuration: 3)
    settle(1)
    attachScreen(kind + "released" + suffix)
    slider.coordinate(withNormalizedOffset: .init(dx: 0.86, dy: 0.5)).tap()
    settle(1.5)
    attachScreen(kind + "last" + suffix)
  }

  @MainActor private func onItsSide(_ kind: String, settings: Bool) {
    readerElement("reader-page-slider").coordinate(withNormalizedOffset: .init(dx: 0.36, dy: 0.5)).tap()
    XCUIDevice.shared.orientation = .landscapeLeft
    defer { XCUIDevice.shared.orientation = .portrait; settle(1.5) }
    settle(2)
    attachScreen(kind + "land" + suffix)
    if readerElement("reader-pages").exists { showPages(kind + "landpages" + suffix) }
    if settings {
      tapReaderControl("reader-settings")
      settle(1.2)
      attachScreen(kind + "landprefs" + suffix)
      closeSettings()
    }
  }

  @MainActor private func leave() {
    setReaderBars(visible: true)
    tapReaderControl("reader-back")
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 20))
  }
}
#endif
