import XCTest

/// A clean simulator, no server account and no seeded library.
final class CISmokeTests: XCTestCase {
  @MainActor func testFirstLaunchAndTabs() throws {
    #if targetEnvironment(simulator)
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "com.example.unifiedreader")
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 45))
    let skip = app.buttons["Not now"].firstMatch
    XCTAssertTrue(skip.waitForExistence(timeout: 30))
    skip.tap()
    for title in ["Library", "Settings", "Library"] {
      let tab = app.tabBars.buttons[title].firstMatch
      XCTAssertTrue(tab.waitForExistence(timeout: 15), "Missing \(title) tab")
      tab.tap()
      XCTAssertTrue(tab.wait(for: \.isSelected, toEqual: true, timeout: 10), "Could not select \(title)")
    }
    #else
    throw XCTSkip("First-launch smoke tests need a new simulator.")
    #endif
  }
}
