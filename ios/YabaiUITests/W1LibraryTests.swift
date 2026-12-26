import XCTest

/// Library flows on the source that is open (Grimmory on the user's phone).
final class W1LibraryTests: XCTestCase {
  override func setUp() { continueAfterFailure = true }

  @MainActor func test1Home() {
    ready()
    look("w1-home")
  }

  @MainActor func test2GridScroll() {
    ready()
    let scroll = app.scrollViews.firstMatch
    mark("grid scroll down start")
    for i in 0..<12 {
      scroll.swipeUp(velocity: .fast)
      if i == 3 || i == 11 { attachScreen("w1-grid-scroll-\(i)") }
    }
    mark("grid scroll down end")
    mark("grid scroll up start")
    for _ in 0..<6 { scroll.swipeDown(velocity: .fast) }
    mark("grid scroll up end")
    // Back to the top: a tap on the selected tab scrolls to the top on iOS.
    tab("Library").tap()
    mark("tap Library (scroll to top)")
    sleep(2)
    attachScreen("w1-after-tab-tap")
    for _ in 0..<12 { scroll.swipeDown(velocity: .fast) }
  }

  @MainActor func test3Filters() {
    ready()
    tapIf(button("Filters"), "Filters")
    sleep(2)
    look("w1-filters")
    app.swipeUp()
    attachScreen("w1-filters-scrolled")
    backOrClose()
    sleep(1)
    attachScreen("w1-after-filters")
  }

  @MainActor func test4Sort() {
    ready()
    tapIf(button("Sort by Last read"), "Sort (Last read)")
    sleep(2)
    look("w1-sort")
    backOrClose()
    sleep(1)
  }

  @MainActor func test5Search() {
    ready()
    tapIf(tab("Search"), "Search tab")
    sleep(2)
    look("w1-search-open")
    let field = app.textFields["library-search-field"].firstMatch
    if field.waitForExistence(timeout: 5) {
      field.tap()
      mark("search typing start")
      field.typeText("house")
      mark("search typing end")
      sleep(3)
      look("w1-search-results")
    } else {
      mark("MISSING search field")
    }
    tapIf(button("Close search"), "Close search")
    sleep(1)
    attachScreen("w1-after-search")
  }

  @MainActor func test6BookPage() {
    ready()
    toTop()
    tapIf(button("Details"), "reading card Details")
    sleep(1)
    look("w1-details-menu")
    let bookPage = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'book page'")).firstMatch
    tapIf(bookPage, "Book page", timeout: 4)
    sleep(2)
    look("w1-book-page")
    app.swipeUp()
    sleep(1)
    attachScreen("w1-book-page-scrolled")
    app.swipeUp()
    sleep(1)
    attachScreen("w1-book-page-scrolled-2")
    backOrClose()
    sleep(1)
    attachScreen("w1-after-book-page")
  }

  @MainActor func test7Downloads() {
    ready()
    tapIf(button("Downloads"), "Downloads")
    sleep(2)
    look("w1-downloads")
    backOrClose()
    sleep(1)
  }

  @MainActor func test8SourceMenu() {
    ready()
    tapIf(button("Grimmory"), "source button")
    sleep(1)
    look("w1-source-menu")
    // Close the menu without choosing.
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).tap()
    sleep(1)
    tapIf(button("More options"), "More options")
    sleep(1)
    look("w1-more-options")
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
  }
}
