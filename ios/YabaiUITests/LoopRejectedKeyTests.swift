#if targetEnvironment(simulator)
import XCTest

extension LoopAcceptanceTests {
  @MainActor func testRejectedTranslationKey() throws {
    let ready = XCTDarwinNotificationExpectation(notificationName: "com.example.unifiedreader.offlineKeyReady")
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-YabaiRejectTranslationKey"]
    defer { app.launchArguments = [] }
    app.launch()
    // Never submit input unless the debug app confirmed its isolated URL session.
    guard XCTWaiter.wait(for: [ready], timeout: 45) == .completed else {
      XCTFail("Offline key transport unavailable")
      return
    }
    let settings = button("loop-dock-settings")
    let landing = app.descendants(matching: .any).matching(
      NSPredicate(format: "identifier IN %@", ["reader-back", "loop-dock-settings"])
    ).firstMatch
    XCTAssertTrue(landing.waitForExistence(timeout: 25))
    let back = readerElement("reader-back")
    if back.exists, back.isHittable { tapReaderControl("reader-back") }
    XCTAssertTrue(settings.wait(for: \.isHittable, toEqual: true, timeout: 25))
    settings.tap()
    XCTAssertTrue(element("Theme").waitForExistence(timeout: 15))
    if !element("Translation").isHittable { app.swipeUp() }
    open("Translation")
    open("DeepL key")
    let field = app.secureTextFields.firstMatch
    XCTAssertTrue(field.waitForExistence(timeout: 10))
    let save = button("Check and save")
    XCTAssertFalse(save.isEnabled)
    RunLoop.current.run(until: Date().addingTimeInterval(0.6))
    attachScreen("key")
    field.tap()
    field.typeText("invalid")
    XCTAssertTrue(save.isEnabled)
    save.tap()
    let rejected = app.descendants(matching: .any).matching(
      NSPredicate(format: "label CONTAINS %@", "DeepL didn't accept this key")
    ).firstMatch
    XCTAssertTrue(rejected.waitForExistence(timeout: 10))
    XCTAssertTrue(field.isEnabled)
    XCTAssertTrue(save.isEnabled)
    RunLoop.current.run(until: Date().addingTimeInterval(0.6))
    attachScreen("badkey")
    open("Cancel")
    XCTAssertTrue(save.waitForNonExistence(timeout: 10))
  }
}
#endif
