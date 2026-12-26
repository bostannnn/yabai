#if targetEnvironment(simulator)
import UIKit
import XCTest

final class LoopCoverPileTests: XCTestCase {
  override func setUpWithError() throws {
    try super.setUpWithError()
    continueAfterFailure = false
    let name = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? ""
    try XCTSkipUnless(name.hasPrefix("Loop QA "), "Requires a disposable Loop QA simulator")
  }

  @MainActor private func element(_ id: String) -> XCUIElement {
    app.descendants(matching: .any).matching(identifier: id).firstMatch
  }

  @MainActor private func launch(_ scene: String, theme: String = "graphite", half: Bool = false) {
    let folder = ProcessInfo.processInfo.environment["LOOP_PILE_COVERS"] ?? NSTemporaryDirectory()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                           "-YabaiPileGallery", folder, "-YabaiPileScene", scene, "-YabaiPileTheme", theme]
    if half { app.launchArguments += ["-YabaiPilePosition", "0.5"] }
    app.launch()
    let identifier = scene == "covers" || scene == "issues" ? "pile-" + scene : "pile-window"
    XCTAssertTrue(element(identifier).waitForExistence(timeout: 15))
  }

  @MainActor func testTouches() {
    launch("scroll")
    let window = element("pile-window")
    func expectBook(_ title: String, _ index: Int, file: StaticString = #filePath, line: UInt = #line) {
      let value = "\(title), \(index) of 24"
      let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: window)
      wait(for: [changed], timeout: 5)
      XCTAssertEqual(window.value as? String, value, file: file, line: line)
    }
    expectBook("Glass Meridian", 1)
    let center = window.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
    center.press(forDuration: 0.08, thenDragTo: center.withOffset(.init(dx: -50, dy: 0)),
                 withVelocity: .init(rawValue: 125), thenHoldForDuration: 0.25)
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.8))
    expectBook("Glass Meridian", 1)

    func flick(_ dx: CGFloat) {
      center.press(forDuration: 0.05, thenDragTo: center.withOffset(.init(dx: dx, dy: 0)),
                   withVelocity: .init(rawValue: 850), thenHoldForDuration: 0)
    }
    flick(-60)
    expectBook("The Salt Orchard", 2)
    flick(60)
    expectBook("Glass Meridian", 1)
    flick(-60)
    flick(-60)
    expectBook("How to Lose a Moon", 3)

    // Leave the window partly visible so its adjustable value is still available after scrolling.
    let first = element("pile-row-5")
    XCTAssertTrue(first.waitForExistence(timeout: 5))
    let before = first.frame.minY
    center.press(forDuration: 0.05, thenDragTo: center.withOffset(.init(dx: 2, dy: -162)),
                 withVelocity: .init(rawValue: 320), thenHoldForDuration: 0.25)
    XCTAssertLessThan(first.frame.minY, before - 100)
    expectBook("How to Lose a Moon", 3)
  }

  @MainActor func testGallery() {
    for theme in ["graphite", "paper", "highContrast"] {
      for scene in ["rest", "half", "covers", "issues", "scroll"] {
        launch(scene == "half" ? "rest" : scene, theme: theme, half: scene == "half")
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.4))
        attachScreen("pile-phone-\(theme)-\(scene)")
      }
    }
  }
}
#endif
