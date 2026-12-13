#if targetEnvironment(simulator)
import XCTest

// XCTest's measure block returns Void. Forward each iteration to the real metric and
// echo its measurements before handing them back to XCTest for the result bundle.
private final class LoggingMetric: NSObject, XCTMetric {
  private let test: String
  private let metric: any XCTMetric

  init(_ metric: any XCTMetric, test: String) {
    self.metric = metric
    self.test = test
  }

  func copy(with zone: NSZone? = nil) -> Any {
    guard let copy = metric.copy(with: zone) as? any XCTMetric else {
      XCTFail("Could not copy \(metric)")
      return self
    }
    return LoggingMetric(copy, test: test)
  }

  func willBeginMeasuring() { metric.willBeginMeasuring?() }
  func didStopMeasuring() { metric.didStopMeasuring?() }

  func reportMeasurements(
    from startTime: XCTPerformanceMeasurementTimestamp, to endTime: XCTPerformanceMeasurementTimestamp
  ) throws -> [XCTPerformanceMeasurement] {
    let results = try metric.reportMeasurements(from: startTime, to: endTime)
    for result in results {
      print("MEASURE \(test) \(result.identifier) \(result.doubleValue) \(result.unitSymbol)")
    }
    return results
  }
}

final class W9SimulatorMeasureTests: XCTestCase {
  private var measureOptions: XCTMeasureOptions {
    let options = XCTMeasureOptions()
    options.iterationCount = 3
    return options
  }

  @MainActor private func launchHome() -> XCUIApplication {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "com.example.unifiedreader")
    app.launchArguments = ["-YabaiSeedSyntheticLibrary", "20000"]
    app.launch()
    let deadline = Date().addingTimeInterval(120)
    let library = app.tabBars.buttons["Library"].firstMatch
    XCTAssertTrue(library.waitForExistence(timeout: 120))
    // The active route survives a relaunch, including the Journal test.
    if !library.isSelected { library.tap() }
    let resume = app.buttons["Continue"].firstMatch
    XCTAssertTrue(resume.waitForExistence(timeout: max(0, deadline.timeIntervalSinceNow)))
    let shelf = app.buttons.matching(NSPredicate(
      format: "label BEGINSWITH %@ AND NOT (identifier BEGINSWITH %@)",
      "A Natural History of the Islands Beyond", "library-grid-card-")).firstMatch
    XCTAssertTrue(shelf.wait(for: \.isHittable, toEqual: true, timeout: max(0, deadline.timeIntervalSinceNow)))
    return app
  }

  @MainActor func testIdleLibrary() {
    let app = launchHome()
    measure(metrics: [LoggingMetric(XCTCPUMetric(application: app), test: #function)],
            options: measureOptions) {
      sleep(8)
    }
  }

  @MainActor func testIdleJournal() {
    let app = launchHome()
    let journal = app.tabBars.buttons["Journal"].firstMatch
    journal.tap()
    XCTAssertTrue(journal.wait(for: \.isSelected, toEqual: true, timeout: 20))
    measure(metrics: [LoggingMetric(XCTCPUMetric(application: app), test: #function)],
            options: measureOptions) {
      sleep(8)
    }
  }

  @MainActor private func firstTile(_ app: XCUIApplication, number: Int) -> XCUIElement {
    app.descendants(matching: .any)["library-grid-card-kavita:item:synthetic-\(number)"].firstMatch
  }

  // All books is a section of the same vertical scroll view, below the shelf strips.
  @MainActor private func showGrid(_ app: XCUIApplication, scroll: XCUIElement) {
    let first = firstTile(app, number: 1)
    let second = firstTile(app, number: 2)
    let resume = app.buttons["Continue"].firstMatch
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
      LoggingMetric(XCTOSSignpostMetric.scrollingAndDecelerationMetric, test: #function),
      LoggingMetric(XCTCPUMetric(application: app), test: #function),
    ], options: options) {
      self.showGrid(app, scroll: scroll)
      self.startMeasuring()
      for _ in 0..<10 { scroll.swipeUp(velocity: .fast) }
      for _ in 0..<10 { scroll.swipeDown(velocity: .fast) }
    }
  }

  @MainActor func testReselectLibrary() {
    let app = launchHome()
    let scroll = app.scrollViews.firstMatch
    showGrid(app, scroll: scroll)
    for _ in 0..<5 { scroll.swipeUp(velocity: .fast) }
    let first = firstTile(app, number: 1)
    let second = firstTile(app, number: 2)
    let away = !(first.exists && first.isHittable) && !(second.exists && second.isHittable)
    let library = app.tabBars.buttons["Library"].firstMatch
    XCTAssertTrue(library.isSelected)
    library.tap()
    let back = first.wait(for: \.isHittable, toEqual: true, timeout: 5) && second.exists && second.isHittable
    print("MEASURE \(#function) firstTilesHittable \(back) scrolledAway=\(away)")
  }
}
#endif
