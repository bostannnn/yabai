import XCTest

/// Simulator only (no server data): first launch, the Connect page, the empty library and the other tabs.
/// Types no credentials; Connect is never pressed.
final class W7SimulatorTests: XCTestCase {
  override func setUp() { continueAfterFailure = true }

  @MainActor func test1FirstLaunch() {
    let app = XCUIApplication(bundleIdentifier: "com.example.unifiedreader")
    let start = Date()
    app.launch()
    mark(String(format: "TIME sim launch %.0f ms", Date().timeIntervalSince(start) * 1000))
    sleep(3)
    look("sim-first-launch")
    let kavita = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Kavita'")).firstMatch
    if tapIf(kavita, "Kavita") {
      sleep(2)
      look("sim-connect-kavita")
      backOrClose()
      sleep(1)
    }
    let grimmory = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Grimmory'")).firstMatch
    if tapIf(grimmory, "Grimmory") {
      sleep(2)
      look("sim-connect-grimmory")
      backOrClose()
      sleep(1)
    }
    tapIf(app.buttons["Not now"].firstMatch, "Not now")
    sleep(3)
    look("sim-empty-library")
    for name in ["Lists", "Journal", "Settings"] {
      tapIf(app.tabBars.buttons[name].firstMatch, "\(name) tab")
      sleep(2)
      look("sim-\(name)")
    }
    // Settings pages, read only.
    for row in ["Reading", "Appearance", "Translation", "Library", "Servers", "About"] {
      let item = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", row)).firstMatch
      if item.exists {
        item.tap(); mark("tap settings \(row)"); sleep(2); look("sim-settings-\(row)")
        backOrClose(); sleep(1)
      }
    }
  }
}
