#if targetEnvironment(simulator)
import UIKit
import XCTest

final class LoopFoldTrialTests: XCTestCase {
  override func setUpWithError() throws {
    try super.setUpWithError()
    continueAfterFailure = false
    let name = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? ""
    try XCTSkipUnless(name.hasPrefix("Loop QA "), "Requires a disposable Loop QA simulator")
  }

  @MainActor func testInPage() throws { try exercise("page") }
  @MainActor func testBehind() throws { try exercise("behind") }

  @MainActor private func element(_ id: String) -> XCUIElement {
    app.descendants(matching: .any).matching(identifier: id).firstMatch
  }

  @MainActor private func pause() {
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.5))
  }

  @MainActor private func exercise(_ way: String) throws {
    try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone)
    XCUIDevice.shared.orientation = .portrait
    app.launchArguments = ["-YabaiFoldTrial", way, "-YabaiFoldMarks"]
    if let folder = ProcessInfo.processInfo.environment["LOOP_PILE_COVERS"] {
      app.launchArguments += ["-YabaiPileGallery", folder]
    }
    app.launch()
    let list = element("fold-list")
    XCTAssertTrue(list.waitForExistence(timeout: 20))
    XCTAssertTrue(element("fold-way-\(way)").isSelected)
    for i in 0..<3 {
      let loaded = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == 'ready'"),
                                             object: element("fold-book-\(i)"))
      wait(for: [loaded], timeout: 15)
    }
    pause()
    let heading = element("fold-heading")
    let open = heading.frame.midY
    let height = app.frame.height
    XCTAssertEqual(open - heading.frame.height / 2, min(540, max(420, height * 0.57)), accuracy: 3)
    attachScreen("fold-\(way)-open")

    let window = element("fold-window")
    for (left, value) in [(true, "The Salt Orchard, 2 of 12"), (false, "Glass Meridian, 1 of 12")] {
      // 128 points turn one book, so a swipe over the whole width would turn two.
      let middle = window.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
      middle.press(forDuration: 0.05, thenDragTo: middle.withOffset(.init(dx: left ? -100 : 100, dy: 0)),
                   withVelocity: .init(rawValue: 600), thenHoldForDuration: 0.1)
      XCTAssertTrue(window.wait(for: \.stringValue, toEqual: value, timeout: 3), window.stringValue)
      XCTAssertEqual(heading.frame.midY, open, accuracy: 2, "A sideways swipe must not move the list")
    }

    func isOpen() -> Bool { heading.exists && abs(heading.frame.midY - open) < 2 }
    func backToTop() {
      for _ in 0..<8 {
        list.swipeDown(velocity: .init(rawValue: 6_000))
        pause()
        if isOpen() { return }
      }
      XCTFail("Did not return to the open header")
    }

    for _ in 0..<6 {
      list.swipeUp(velocity: .init(rawValue: 6_000))
      pause()
      XCTAssertFalse(isOpen())
      backToTop()
    }

    let range = CGFloat(try XCTUnwrap((heading.value as? String).flatMap(Int.init)))
    let start = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.74))
    let finish = start.withOffset(.init(dx: 0, dy: -range))
    start.press(forDuration: 0.1, thenDragTo: finish, withVelocity: .init(rawValue: 180), thenHoldForDuration: 0.3)
    pause()
    XCTAssertEqual(heading.frame.midY, open - range, accuracy: 3)
    attachScreen("fold-\(way)-up")
    finish.press(forDuration: 0.1, thenDragTo: start, withVelocity: .init(rawValue: 180), thenHoldForDuration: 0.3)
    pause()
    XCTAssertTrue(isOpen())

    // The press is synchronous. Schedule the screenshot inside its stationary hold.
    let half = range / 2
    let fire = Date(timeIntervalSinceNow: Double(half) / 180 + 1)
    let timer = Timer(fireAt: fire, interval: 0, target: self, selector: #selector(held(_:)),
                      userInfo: way, repeats: false)
    RunLoop.main.add(timer, forMode: .common)
    start.press(forDuration: 0.1, thenDragTo: start.withOffset(.init(dx: 0, dy: -half)),
                withVelocity: .init(rawValue: 180), thenHoldForDuration: 2.5)
    XCTAssertFalse(timer.isValid, "The screenshot timer must fire before the drag returns")
    timer.invalidate()
    pause()
    XCTAssertEqual(heading.frame.midY, open - range, accuracy: 3, "Halfway should snap up")
    backToTop()
    XCTAssertTrue(isOpen())
    XCTAssertTrue(window.isHittable)
    let first = element("fold-book-0")
    XCTAssertTrue(first.isHittable)
    first.tap()
    XCTAssertEqual(first.value as? String, "tapped")
  }

  @MainActor @objc private func held(_ timer: Timer) {
    if let way = timer.userInfo as? String { attachScreen("fold-\(way)-half") }
  }
}

private extension XCUIElement {
  var stringValue: String { value as? String ?? "" }
}
#endif
