import XCTest

/// The book page (long-press a cover › Book page), Journal on real data, and the Settings pages, read-only:
/// every page is opened, looked at and closed; nothing is changed.
final class W8RemainingTests: XCTestCase {
  override func setUp() { continueAfterFailure = true }

  @MainActor func test1BookPage() {
    ready()
    toTop()
    let scroll = app.scrollViews.firstMatch
    scroll.swipeUp()
    sleep(2)
    let card = app.descendants(matching: .any)
      .matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-'")).firstMatch
    if card.waitForExistence(timeout: 5) {
      card.press(forDuration: 1.2)
    } else {
      mark("MISSING grid card, long-pressing the grid's first cover by coordinate")
      app.coordinate(withNormalizedOffset: CGVector(dx: 0.27, dy: 0.55)).press(forDuration: 1.2)
    }
    sleep(1)
    look("w8-context-menu")
    let bookPage = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'book page'")).firstMatch
    let t0 = Date()
    tapIf(bookPage, "Book page", timeout: 4)
    sleep(2)
    mark(String(format: "TIME book page shown after %.0f ms incl. 2 s", Date().timeIntervalSince(t0) * 1000))
    look("w8-book-page")
    app.swipeUp()
    sleep(1)
    attachScreen("w8-book-page-scrolled")
    app.swipeUp()
    sleep(1)
    attachScreen("w8-book-page-scrolled-2")
    backOrClose()
    sleep(1)
    attachScreen("w8-after-book-page")
  }

  @MainActor func test2Journal() {
    ready()
    tapIf(tab("Journal"), "Journal tab")
    sleep(2)
    look("w8-journal")
    tapIf(button("Year"), "Year")
    sleep(2)
    look("w8-journal-year")
    app.swipeUp()
    sleep(1)
    attachScreen("w8-journal-year-scrolled")
    app.swipeDown()
    tapIf(button("Month"), "Month")
    sleep(1)
    tapIf(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Friday 11 December'")).firstMatch, "day 11")
    sleep(2)
    look("w8-journal-day")
    backOrClose()
    sleep(1)
    app.swipeUp()
    sleep(1)
    attachScreen("w8-journal-scrolled")
    app.swipeUp()
    sleep(1)
    attachScreen("w8-journal-scrolled-2")
  }

  @MainActor func test3SettingsPages() {
    ready()
    tapIf(tab("Settings"), "Settings tab")
    sleep(2)
    for row in ["Theme", "Kavita", "Grimmory", "Reading progress sync", "Filter chips", "Tags", "Source order",
                "Translation"] {
      let el = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", row)).firstMatch
      if !el.exists || !el.isHittable { app.swipeUp(); sleep(1) }
      let t0 = Date()
      tapIf(el, "Settings › \(row)")
      sleep(2)
      mark(String(format: "TIME settings %@ shown %.0f ms incl. 2 s", row, Date().timeIntervalSince(t0) * 1000))
      look("w8-settings-\(row.replacingOccurrences(of: " ", with: "-"))")
      app.swipeUp()
      sleep(1)
      attachScreen("w8-settings-\(row.replacingOccurrences(of: " ", with: "-"))-scrolled")
      backOrClose()
      sleep(1)
    }
    app.swipeUp()
    app.swipeUp()
    sleep(1)
    look("w8-settings-bottom")
    tapIf(tab("Library"), "Library tab")
  }
}
