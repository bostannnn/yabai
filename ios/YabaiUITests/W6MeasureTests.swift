import XCTest

/// One pass over the flows for a trace recorded around it (`xctrace record --launch`).
/// Marks (`WALK <epoch> ...`) let the trace be cut by flow. Net effect on the user's data: none
/// beyond the two in-progress books' last-read time (each ends on the page it started on).
final class W6MeasureTests: XCTestCase {
  override func setUp() { continueAfterFailure = true }

  @MainActor func test1Flows() {
    mark("M start")
    let launchWait = Date()
    // Walkthrough 2: `ready()` also leaves a reader the app restored at launch.
    ready()
    mark(String(format: "TIME tab bar after activate %.0f ms", Date().timeIntervalSince(launchWait) * 1000))
    // Walkthrough 2 attaches xctrace to the running app (launching it from xctrace lost the recording when
    // xcodebuild connected): give the recording time to start.
    sleep(15)
    toTop()
    mark("M idle-home start"); sleep(8); mark("M idle-home end")

    let scroll = app.scrollViews.firstMatch
    mark("M grid-scroll start")
    for _ in 0..<15 { scroll.swipeUp(velocity: .fast) }
    for _ in 0..<15 { scroll.swipeDown(velocity: .fast) }
    mark("M grid-scroll end")
    toTop()

    mark("M filters start")
    tapIf(button("Filters"), "Filters"); sleep(2); app.swipeUp(); sleep(1); tapIf(button("Close"), "Close Filters")
    mark("M filters end"); sleep(1)
    mark("M sort start")
    tapIf(button("Sort by Last read"), "Sort"); sleep(2); tapIf(button("Close"), "Close Sort")
    mark("M sort end"); sleep(1)

    mark("M search start")
    tapIf(tab("Search"), "Search tab")
    let field = app.textFields["library-search-field"].firstMatch
    if field.waitForExistence(timeout: 5) { field.typeText("house"); sleep(3); attachScreen("m-search-results") }
    tapIf(button("Close search"), "Close search")
    mark("M search end"); sleep(1)

    for name in ["Lists", "Journal", "Settings", "Library"] {
      mark("M tab-\(name) start")
      let t0 = Date()
      tapIf(tab(name), "\(name) tab")
      sleep(2)
      mark(String(format: "M tab-%@ end (%.0f ms incl. 2 s)", name, Date().timeIntervalSince(t0) * 1000))
      attachScreen("m-tab-\(name)")
    }
    toTop()

    // EPUB: opens with its bars showing; side taps keep them; Back arrow at the top start.
    mark("M epub-open start")
    tapIf(button("Continue"), "Continue (EPUB)")
    _ = app.otherElements["epub-reader-viewport"].waitForExistence(timeout: 30)
    mark("M epub-open end")
    mark("M epub-idle start"); sleep(8); mark("M epub-idle end")
    mark("M epub-turns start")
    for _ in 0..<3 { tapAt(0.9, 0.5, "right zone"); sleep(1) }
    for _ in 0..<3 { tapAt(0.12, 0.5, "left zone"); sleep(1) }
    mark("M epub-turns end")
    attachScreen("m-epub-after-turns")
    mark("M epub-leave start")
    setReaderBars(visible: true)
    tapReaderControl("reader-back")
    _ = app.tabBars.firstMatch.waitForExistence(timeout: 30)
    mark("M epub-leave end")
    sleep(2)
    attachScreen("m-after-epub")

    // Comic on Kavita.
    toTop()
    mark("M source-kavita start")
    pickSource("Kavita", from: "Grimmory")
    _ = button("Continue").waitForExistence(timeout: 30)
    mark("M source-kavita end")
    sleep(3)
    toTop()
    mark("M comic-open start")
    tapIf(button("Continue"), "Continue (comic)")
    sleep(3)
    mark("M comic-open end")
    mark("M comic-idle start"); sleep(8); mark("M comic-idle end")
    mark("M comic-turns start")
    for _ in 0..<2 { tapAt(0.9, 0.5, "right zone"); sleep(1) }
    for _ in 0..<2 { tapAt(0.12, 0.5, "left zone"); sleep(1) }
    mark("M comic-turns end")
    attachScreen("m-comic-after-turns")
    mark("M comic-leave start")
    setReaderBars(visible: true)
    tapReaderControl("reader-back")
    _ = app.tabBars.firstMatch.waitForExistence(timeout: 30)
    mark("M comic-leave end")
    sleep(2)
    attachScreen("m-after-comic")
    toTop()
    mark("M source-grimmory start")
    pickSource("Grimmory", from: "Kavita")
    _ = button("Continue").waitForExistence(timeout: 30)
    mark("M source-grimmory end")
    sleep(3)

    mark("M background start")
    XCUIDevice.shared.press(.home)
    sleep(8)
    app.activate()
    _ = app.tabBars.firstMatch.waitForExistence(timeout: 60)
    mark("M background end")
    sleep(3)
    attachScreen("m-end")
    mark("M end")
  }
}
