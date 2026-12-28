import XCTest

/// Phone walkthrough 2 (ios/reviews/phone-walkthrough-2.md): what walkthrough 1 could not check, and the items
/// slices 66 to 72 left for the phone. Read-only like the other walks: every page turn is turned back, each book
/// ends on the page it started on (checked by the page slider's value), nothing is marked, deleted or changed.
final class W11PhoneWalk2Tests: XCTestCase {
  override func setUp() { continueAfterFailure = true }

  override func tearDown() {
    XCUIDevice.shared.orientation = .portrait
    super.tearDown()
  }

  // MARK: Helpers

  /// The page slider's value ("Page 78 of 202"), with the bars shown.
  @MainActor
  private func pageValue(_ name: String) -> String {
    setReaderBars(visible: true)
    let slider = readerElement("reader-page-slider")
    _ = slider.waitForExistence(timeout: 10)
    let value = (slider.value as? String) ?? "?"
    mark("PAGE \(name): \(value)")
    return value
  }

  /// A drag from a point to a point, as fractions of the window.
  @MainActor
  private func drag(_ from: CGVector, _ to: CGVector, _ name: String, hold: TimeInterval = 0.05) {
    let start = app.coordinate(withNormalizedOffset: from)
    let end = app.coordinate(withNormalizedOffset: to)
    start.press(forDuration: hold, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
    mark("drag \(name)")
  }

  /// Turns with side taps until the slider reads `target`, at most `limit` taps.
  @MainActor
  private func restorePage(to target: String, limit: Int = 4) {
    for _ in 0..<limit {
      let now = pageValue("restore check")
      if now == target { return }
      let nowPage = Self.firstNumber(now), targetPage = Self.firstNumber(target)
      guard let nowPage, let targetPage else { return }
      tapAt(nowPage < targetPage ? 0.9 : 0.12, 0.5, nowPage < targetPage ? "restore forward" : "restore back")
      sleep(2)
    }
    mark("RESTORE result: \(pageValue("restore final")) (target \(target))")
  }

  private static func firstNumber(_ text: String) -> Int? {
    let digits = text.drop { !$0.isNumber }.prefix { $0.isNumber }
    return Int(digits)
  }

  @MainActor
  private func waitForReader(_ viewport: String, _ name: String, start: Date) {
    _ = readerElement(viewport).waitForExistence(timeout: 45)
    _ = readerElement("reader-opening").waitForNonExistence(timeout: 45)
    mark(String(format: "TIME %@ open %.0f ms", name, Date().timeIntervalSince(start) * 1000))
  }

  /// Counts the columns of the grid cards whose identifier starts with `prefix` (distinct x of the first 12).
  @MainActor
  private func columns(_ prefix: String, _ name: String) {
    let cards = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix))
    var xs = Set<Int>()
    var widths: [Int] = []
    for index in 0..<min(cards.count, 12) {
      let frame = cards.element(boundBy: index).frame
      if frame.width > 0 { xs.insert(Int(frame.minX.rounded())); widths.append(Int(frame.width.rounded())) }
    }
    mark("COLUMNS \(name): \(xs.count) (x \(xs.sorted()), widths \(widths.prefix(6)))")
  }

  // MARK: Launch screen and icon

  @MainActor func test01LaunchScreenAndIcon() {
    ready()
    XCUIDevice.shared.press(.home)
    sleep(2)
    // The icon: the first home page, then a search for the app name shows its icon.
    attachScreen("w11-home-screen")
    app.terminate()
    sleep(3)
    let start = Date()
    app.activate()
    var shots = 0
    while Date().timeIntervalSince(start) < 6 {
      attachScreen(String(format: "w11-launch-%04.1fs", Date().timeIntervalSince(start)))
      shots += 1
    }
    let tabs = app.tabBars.firstMatch.waitForExistence(timeout: 60)
    mark(String(format: "TIME launch to tab bar %.0f ms (%@), %d shots", Date().timeIntervalSince(start) * 1000,
      tabs ? "ok" : "no tab bar", shots))
    look("w11-after-launch")
  }

  // MARK: Comic: one page per tap, landscape, rotate during a curl, the edge swipe, sheets

  @MainActor func test02Comic() {
    ready()
    toTop()
    pickSource("Kavita", from: "Grimmory")
    _ = libraryPileElement.waitForExistence(timeout: 30)
    sleep(2)
    toTop()
    let start = Date()
    tapIf(libraryPileElement, "Continue (comic)")
    waitForReader(ReaderWalkBook.comic.viewport, "comic", start: start)
    let start78 = pageValue("comic start")
    look("w11-comic-bars")  // the tree's order is the VoiceOver order over the bars

    // One tap, one page (walkthrough 1: 78 -> 80).
    tapAt(0.9, 0.5, "right zone")
    sleep(2)
    let after = pageValue("comic after one right tap")
    attachScreen("w11-comic-after-right-tap")
    tapAt(0.12, 0.5, "left zone")
    sleep(2)
    _ = pageValue("comic after one left tap")

    // Swipes from inside the page turn; a pair returns.
    setReaderBars(visible: false)
    drag(CGVector(dx: 0.75, dy: 0.5), CGVector(dx: 0.15, dy: 0.5), "page swipe forward")
    sleep(2)
    _ = pageValue("comic after swipe forward")
    setReaderBars(visible: false)
    drag(CGVector(dx: 0.25, dy: 0.5), CGVector(dx: 0.9, dy: 0.5), "page swipe back (from 25 %)")
    sleep(2)
    _ = pageValue("comic after swipe back")
    restorePage(to: start78)

    // The status bar under the settings sheet.
    tapReaderControl("reader-settings")
    sleep(2)
    look("w11-comic-settings-sheet")
    tapReaderControl(ReaderWalkBook.comic.settingsClose)
    sleep(1)

    // Landscape: spreads, a turn there and back.
    XCUIDevice.shared.orientation = .landscapeLeft
    sleep(3)
    attachScreen("w11-comic-landscape")
    let landscape = pageValue("comic landscape")
    look("w11-comic-landscape-bars")
    setReaderBars(visible: false)
    tapAt(0.9, 0.5, "landscape right zone")
    sleep(2)
    _ = pageValue("comic landscape after right tap")
    attachScreen("w11-comic-landscape-turned")
    setReaderBars(visible: false)
    tapAt(0.1, 0.5, "landscape left zone")
    sleep(2)
    _ = pageValue("comic landscape after left tap (expect \(landscape))")

    // Rotate during a turn (Open questions: a tap curl still animating when the phone rotates).
    setReaderBars(visible: false)
    tapAt(0.9, 0.5, "landscape right zone, then rotate at once")
    XCUIDevice.shared.orientation = .portrait
    sleep(3)
    attachScreen("w11-comic-rotated-during-turn")
    _ = pageValue("comic after rotate during turn")
    restorePage(to: start78)
    _ = pageValue("comic restored (expect \(start78), one tap gave \(after))")

    // The left edge leaves the book (bars hidden, as when reading).
    setReaderBars(visible: false)
    let edgeStart = Date()
    drag(CGVector(dx: 0.004, dy: 0.5), CGVector(dx: 0.8, dy: 0.5), "comic left edge swipe")
    let left = app.tabBars.firstMatch.waitForExistence(timeout: 10)
    mark(String(format: "EDGE comic left the book: %@ after %.0f ms", left ? "yes" : "no", Date().timeIntervalSince(edgeStart) * 1000))
    attachScreen("w11-comic-after-edge-swipe")
    if !left {
      _ = pageValue("comic after a failed edge swipe")
      restorePage(to: start78)
      tapReaderControl("reader-back")
      _ = app.tabBars.firstMatch.waitForExistence(timeout: 30)
    }
    sleep(2)
    toTop()
    pickSource("Grimmory", from: "Kavita")
    _ = libraryPileElement.waitForExistence(timeout: 30)
  }

  // MARK: EPUB: page swipes against the edge swipe, landscape, sheets

  @MainActor func test03Epub() {
    ready()
    toTop()
    let start = Date()
    tapIf(libraryPileElement, "Continue (EPUB)")
    waitForReader(ReaderWalkBook.epub.viewport, "epub", start: start)
    let start151 = pageValue("epub start")
    look("w11-epub-bars")

    setReaderBars(visible: false)
    drag(CGVector(dx: 0.75, dy: 0.5), CGVector(dx: 0.15, dy: 0.5), "epub page swipe forward")
    sleep(2)
    _ = pageValue("epub after swipe forward")
    setReaderBars(visible: false)
    drag(CGVector(dx: 0.12, dy: 0.5), CGVector(dx: 0.9, dy: 0.5), "epub page swipe back (from 12 %)")
    sleep(2)
    _ = pageValue("epub after swipe back")
    restorePage(to: start151)

    tapReaderControl("reader-settings")
    sleep(2)
    look("w11-epub-settings-sheet")
    tapReaderControl(ReaderWalkBook.epub.settingsClose)
    sleep(1)
    tapReaderControl(ReaderWalkBook.epub.dockButton)
    sleep(2)
    attachScreen("w11-epub-contents-sheet")
    tapReaderControl(ReaderWalkBook.epub.dockClose)
    sleep(1)

    XCUIDevice.shared.orientation = .landscapeLeft
    sleep(4)
    attachScreen("w11-epub-landscape")
    _ = pageValue("epub landscape")
    look("w11-epub-landscape-bars")
    XCUIDevice.shared.orientation = .portrait
    sleep(4)
    _ = pageValue("epub back in portrait (expect \(start151))")
    restorePage(to: start151)

    setReaderBars(visible: false)
    let edgeStart = Date()
    drag(CGVector(dx: 0.004, dy: 0.5), CGVector(dx: 0.8, dy: 0.5), "epub left edge swipe")
    let left = app.tabBars.firstMatch.waitForExistence(timeout: 10)
    mark(String(format: "EDGE epub left the book: %@ after %.0f ms", left ? "yes" : "no", Date().timeIntervalSince(edgeStart) * 1000))
    attachScreen("w11-epub-after-edge-swipe")
    if !left {
      _ = pageValue("epub after a failed edge swipe")
      restorePage(to: start151)
      tapReaderControl("reader-back")
      _ = app.tabBars.firstMatch.waitForExistence(timeout: 30)
    }
  }

  // MARK: PDF (Grimmory): open, a turn there and back, landscape, leave on its first page

  @MainActor func test04Pdf() {
    ready()
    tapIf(button("library-search"), "Search")
    let field = app.textFields["library-search-field"].firstMatch
    guard field.waitForExistence(timeout: 8) else { mark("MISSING search field"); return }
    field.tap()
    field.typeText("Subway Art")
    sleep(3)
    look("w11-pdf-search")
    let result = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Subway Art'")).firstMatch
    let start = Date()
    guard tapIf(result, "Subway Art result") else { tapIf(button("search-cancel"), "Cancel search"); return }
    let opened = readerElement("reader-opening").waitForExistence(timeout: 10) || readerElement("reader-back").exists
    mark("pdf reader appeared: \(opened)")
    _ = readerElement("reader-opening").waitForNonExistence(timeout: 90)
    mark(String(format: "TIME pdf open %.0f ms", Date().timeIntervalSince(start) * 1000))
    sleep(2)
    look("w11-pdf-opened")
    let first = pageValue("pdf start")
    look("w11-pdf-bars")
    setReaderBars(visible: false)
    tapAt(0.9, 0.5, "pdf right zone")
    sleep(3)
    _ = pageValue("pdf after right tap")
    attachScreen("w11-pdf-turned")
    setReaderBars(visible: false)
    tapAt(0.12, 0.5, "pdf left zone")
    sleep(3)
    _ = pageValue("pdf after left tap")
    restorePage(to: first)
    XCUIDevice.shared.orientation = .landscapeLeft
    sleep(4)
    attachScreen("w11-pdf-landscape")
    _ = pageValue("pdf landscape")
    XCUIDevice.shared.orientation = .portrait
    sleep(3)
    _ = pageValue("pdf portrait again (expect \(first))")
    restorePage(to: first)
    // Idle with the bars hidden, then leave through Back.
    setReaderBars(visible: false)
    mark("M pdf-idle start"); sleep(8); mark("M pdf-idle end")
    setReaderBars(visible: true)
    let leave = Date()
    tapReaderControl("reader-back")
    let back = app.tabBars.firstMatch.waitForExistence(timeout: 30) || button("search-cancel").waitForExistence(timeout: 5)
    mark(String(format: "TIME pdf leave %.0f ms (%@)", Date().timeIntervalSince(leave) * 1000, back ? "ok" : "stuck"))
    attachScreen("w11-pdf-left")
    for label in ["search-cancel", "Cancel"] where button(label).exists { button(label).tap() }
    sleep(1)
  }

  // MARK: Library: three columns, reselect, the book page title, the faded scroll edge

  @MainActor func test05Library() {
    ready()
    toTop()
    let scroll = app.scrollViews.firstMatch
    scroll.swipeUp()
    scroll.swipeUp()
    sleep(2)
    attachScreen("w11-all-books")
    columns("library-grid-card-", "All books (Grimmory)")
    for _ in 0..<6 { scroll.swipeUp(velocity: .fast) }
    sleep(1)
    let reselect = Date()
    tab("Library").tap()
    let top = libraryPileElement.waitForExistence(timeout: 5) && libraryPileElement.isHittable
    mark(String(format: "RESELECT Library: top %@ after %.0f ms", top ? "yes" : "no", Date().timeIntervalSince(reselect) * 1000))
    attachScreen("w11-after-reselect")

    // The book page, scrolled: its header should carry the title.
    toTop()
    scroll.swipeUp()
    sleep(2)
    let card = app.descendants(matching: .any)
      .matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-'")).firstMatch
    if card.waitForExistence(timeout: 5) { card.press(forDuration: 1.2) }
    sleep(1)
    tapIf(app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'book page'")).firstMatch, "Book page", timeout: 4)
    sleep(2)
    look("w11-book-page")
    app.swipeUp()
    sleep(1)
    app.swipeUp()
    sleep(1)
    look("w11-book-page-scrolled")
    backOrClose()
    sleep(1)

    // Sheets: the status bar under Filters.
    toTop()
    tapIf(button("Filters"), "Filters")
    sleep(2)
    attachScreen("w11-filters-sheet")
    tapIf(button("Close"), "Close Filters")
    sleep(1)

    // Settings and Journal scrolled: the faded edge under the status bar.
    tapIf(tab("Settings"), "Settings tab")
    sleep(2)
    look("w11-settings")
    app.swipeUp()
    sleep(1)
    attachScreen("w11-settings-scrolled")
    tapIf(tab("Journal"), "Journal tab")
    sleep(2)
    app.swipeUp()
    sleep(1)
    attachScreen("w11-journal-scrolled")
    tapIf(tab("Library"), "Library tab")
    sleep(1)
  }

  // MARK: Kavita: series page columns, the Kavita settings page

  @MainActor func test06Kavita() {
    ready()
    toTop()
    pickSource("Kavita", from: "Grimmory")
    _ = libraryPileElement.waitForExistence(timeout: 30)
    sleep(2)
    let scroll = app.scrollViews.firstMatch
    scroll.swipeUp()
    scroll.swipeUp()
    sleep(2)
    attachScreen("w11-kavita-all")
    columns("library-grid-card-", "Kavita series grid")
    let card = app.descendants(matching: .any)
      .matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-'")).firstMatch
    let start = Date()
    tapIf(card, "first Kavita series")
    sleep(3)
    mark(String(format: "TIME series open +3s %.0f ms", Date().timeIntervalSince(start) * 1000))
    look("w11-kavita-series")
    columns("library-grid-card-", "series issues")
    app.swipeUp()
    sleep(1)
    attachScreen("w11-kavita-series-scrolled")
    backOrClose()
    sleep(2)
    toTop()
    pickSource("Grimmory", from: "Kavita")
    _ = libraryPileElement.waitForExistence(timeout: 30)

    tapIf(tab("Settings"), "Settings tab")
    sleep(2)
    let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Kavita'")).firstMatch
    if !row.exists { app.swipeUp(); sleep(1) }
    let t0 = Date()
    if tapIf(row, "Settings › Kavita") {
      sleep(2)
      mark(String(format: "TIME settings Kavita shown %.0f ms incl. 2 s", Date().timeIntervalSince(t0) * 1000))
      look("w11-settings-kavita")
      app.swipeUp()
      sleep(1)
      attachScreen("w11-settings-kavita-scrolled")
      backOrClose()
      sleep(1)
    } else {
      look("w11-settings-no-kavita-row")
    }
    tapIf(tab("Library"), "Library tab")
  }

  // MARK: Put the EPUB back on the page it had before walkthrough 2 (page 152, 0.369, from the phone's DB)

  /// Taps the progress track at a fraction and corrects from the page it shows, until the slider reads `target`.
  @MainActor
  private func restoreByTrack(target: Int, pageCount: Int, fraction start: Double, tries: Int = 8) {
    var fraction = start
    for attempt in 0..<tries {
      setReaderBars(visible: true)
      let slider = readerElement("reader-page-slider")
      guard slider.waitForExistence(timeout: 10) else { mark("MISSING slider"); return }
      slider.coordinate(withNormalizedOffset: CGVector(dx: fraction, dy: 0.5)).tap()
      sleep(3)
      let now = Self.firstNumber(pageValue(String(format: "track tap %d at %.4f", attempt, fraction))) ?? target
      if now == target { break }
      fraction += Double(target - now) / Double(pageCount)
      fraction = min(max(fraction, 0.001), 0.999)
    }
    mark("RESTORE track result: \(pageValue("track final")) (target \(target))")
  }

  @MainActor func test08RestoreEpub() {
    ready()
    toTop()
    let start = Date()
    tapIf(libraryPileElement, "Continue (EPUB)")
    waitForReader(ReaderWalkBook.epub.viewport, "epub", start: start)
    _ = pageValue("epub before restore")
    restoreByTrack(target: 152, pageCount: 408, fraction: 0.3691)
    sleep(3)
    setReaderBars(visible: true)
    tapReaderControl("reader-back")
    _ = app.tabBars.firstMatch.waitForExistence(timeout: 30)
    sleep(3)
  }

  // MARK: Idle library after a minute (for an Animation Hitches recording attached around it)

  @MainActor func test07LongIdleAndScroll() {
    ready()
    toTop()
    mark("M long-idle start"); sleep(30); mark("M long-idle end")
    let scroll = app.scrollViews.firstMatch
    mark("M late-scroll start")
    for _ in 0..<10 { scroll.swipeUp(velocity: .fast) }
    for _ in 0..<10 { scroll.swipeDown(velocity: .fast) }
    mark("M late-scroll end")
    toTop()
    tapIf(tab("Lists"), "Lists tab")
    sleep(3)
    mark("M lists-again end")
    tapIf(tab("Library"), "Library tab")
    sleep(2)
  }
}
