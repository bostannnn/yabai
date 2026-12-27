#if targetEnvironment(simulator)
import XCTest

// The metrics are read from the result bundle (`xcrun xcresulttool get test-results metrics`):
// wrapping XCTest's own metrics in a custom XCTMetric breaks their harvesting.
final class W9SimulatorMeasureTests: XCTestCase {
  private var measureOptions: XCTMeasureOptions {
    let options = XCTMeasureOptions()
    options.iterationCount = 3
    return options
  }

  @MainActor private func launchHome() -> XCUIApplication {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "com.example.unifiedreader")
    app.launchArguments = ["-YabaiSeedSyntheticLibrary", "20000", "-YabaiSeedStartOnKavita"]
    app.launch()
    let deadline = Date().addingTimeInterval(120)
    let library = app.tabBars.buttons["Library"].firstMatch
    XCTAssertTrue(library.waitForExistence(timeout: 120))
    // The active route survives a relaunch, including the Journal test.
    if !library.isSelected { library.tap() }
    let resume = app.descendants(matching: .any)["library-pile"].firstMatch
    XCTAssertTrue(resume.waitForExistence(timeout: max(0, deadline.timeIntervalSinceNow)))
    func front(_ title: String) {
      let predicate = NSPredicate(format: "value CONTAINS %@", title)
      wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: resume)],
           timeout: max(0, deadline.timeIntervalSinceNow))
    }
    front("The Lighthouse at the Far End")
    let center = resume.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.28))
    let offset = min(150, resume.frame.width * 0.3)
    center.withOffset(.init(dx: offset, dy: 0)).tap()
    front("A Natural History of the Islands Beyond")
    center.withOffset(.init(dx: -offset, dy: 0)).tap()
    front("The Lighthouse at the Far End")
    return app
  }

  @MainActor func testIdleLibrary() {
    let app = launchHome()
    // Let the launch recompute of the 20,000-item catalog settle.
    sleep(20)
    measure(metrics: [XCTCPUMetric(application: app)],
            options: measureOptions) {
      sleep(8)
    }
  }

  @MainActor func testIdleJournal() {
    let app = launchHome()
    let journal = app.tabBars.buttons["Journal"].firstMatch
    journal.tap()
    XCTAssertTrue(journal.wait(for: \.isSelected, toEqual: true, timeout: 20))
    sleep(20)
    measure(metrics: [XCTCPUMetric(application: app)],
            options: measureOptions) {
      sleep(8)
    }
  }

  @MainActor private func firstTile(_ app: XCUIApplication, number: Int) -> XCUIElement {
    app.descendants(matching: .any)["library-grid-card-kavita:item:synthetic-\(number)"].firstMatch
  }

  // All books is a section of the same vertical scroll view, below the pile.
  @MainActor private func showGrid(_ app: XCUIApplication, scroll: XCUIElement) {
    let first = firstTile(app, number: 1)
    let second = firstTile(app, number: 2)
    let resume = app.descendants(matching: .any)["library-pile"].firstMatch
    for _ in 0..<4 {
      if first.exists && first.isHittable && second.exists && second.isHittable { return }
      if resume.exists && resume.isHittable {
        scroll.swipeUp(velocity: .slow)
      } else {
        scroll.swipeDown(velocity: .slow)
      }
    }
    XCTAssertTrue(first.isHittable && second.isHittable, "Expected the first two All books tiles")
  }

  @MainActor func testScrollAllBooks() {
    let app = launchHome()
    let scroll = app.scrollViews.firstMatch
    let options = measureOptions
    options.invocationOptions = [.manuallyStart]
    measure(metrics: [
      XCTOSSignpostMetric.scrollingAndDecelerationMetric,
      XCTCPUMetric(application: app),
    ], options: options) {
      self.showGrid(app, scroll: scroll)
      self.startMeasuring()
      for _ in 0..<10 { scroll.swipeUp(velocity: .fast) }
      for _ in 0..<10 { scroll.swipeDown(velocity: .fast) }
    }
  }

  @MainActor func testReselectLibrary() throws {
    let app = launchHome()
    let scroll = app.scrollViews.firstMatch
    let resume = app.descendants(matching: .any)["library-pile"].firstMatch
    XCTAssertTrue(resume.wait(for: \.isHittable, toEqual: true, timeout: 5))
    let initialY = resume.frame.midY
    showGrid(app, scroll: scroll)
    for _ in 0..<5 { scroll.swipeUp(velocity: .fast) }
    let away = !resume.exists || !resume.isHittable
    XCTAssertTrue(away, "The five swipes must take the reading card off screen")
    let library = app.tabBars.buttons["Library"].firstMatch
    XCTAssertTrue(library.isSelected)
    library.tap()
    let deadline = Date().addingTimeInterval(5)
    var returnedY: CGFloat?
    repeat {
      if resume.exists && resume.isHittable {
        returnedY = resume.frame.midY
        if let returnedY, abs(returnedY - initialY) <= 3 { break }
      }
      RunLoop.current.run(until: Date().addingTimeInterval(0.1))
    } while Date() < deadline
    print("MEASURE \(#function) continueY=\(initialY) returnedY=\(String(describing: returnedY)) scrolledAway=\(away)")
    XCTAssertEqual(try XCTUnwrap(returnedY), initialY, accuracy: 10, "Reselecting Library must restore the reading card")
  }
}
#endif
