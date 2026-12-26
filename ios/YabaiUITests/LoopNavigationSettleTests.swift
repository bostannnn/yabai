#if targetEnvironment(simulator)
import XCTest

/// Opening a page has to end. XCTest waits up to a minute for an app that keeps drawing, so a page that redraws itself
/// for ever passes every other walk and only makes it slow. Needs no server. Run on a "Loop QA …" simulator.
@MainActor
final class LoopNavigationSettleTests: XCTestCase {
  /// A push takes well under a second; this leaves room for a busy Mac.
  private static let settled: TimeInterval = 8

  override func setUpWithError() throws {
    try super.setUpWithError()
    let name = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? ""
    try XCTSkipUnless(name.hasPrefix("Loop QA "), "Requires a disposable simulator")
  }

  func testServerFormSettles() {
    var times: [String] = []
    for round in 1...3 {
      for source in ["Kavita", "Grimmory"] {
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-YabaiLoopbackSession"]
        app.launchEnvironment["YABAI_LOOP_FIXTURE_ID"] = UUID().uuidString
        app.launch()
        let server = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", source)).firstMatch
        XCTAssertTrue(server.waitForExistence(timeout: 30))
        let start = Date()
        // The tap returns once the app is idle.
        server.tap()
        XCTAssertTrue(button("Connect").waitForExistence(timeout: 30))
        let took = Date().timeIntervalSince(start)
        times.append(String(format: "%@ %d: %.1f s", source, round, took))
        XCTAssertLessThan(took, Self.settled, "\(source)'s form went on drawing after it opened")
      }
    }
    mark("SETTLE " + times.joined(separator: ", "))
  }
}
#endif
