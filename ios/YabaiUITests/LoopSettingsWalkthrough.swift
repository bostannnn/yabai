#if targetEnvironment(simulator)
import XCTest

/// Settings and sources, page by page, under Loop's scene names. Run on a new "Loop QA …" simulator with the loopback
/// fixture in docs/design/loop-system/implementation/native/acceptance/kavita_fixture.py: `testAddingASource` with
/// its default start (the first sign-in and the first sync fail), `testSettingsPages` with `--ready`.
/// `TEST_RUNNER_LOOP_THEME="High Contrast"` walks the settings pages in that theme. `testImportingAFile` needs
/// Damaged.cbz (not an archive) and Long.cbz (large enough to watch) in On My iPhone; it is skipped without them.
@MainActor
final class LoopSettingsWalkthrough: XCTestCase {
  override func setUpWithError() throws {
    try super.setUpWithError()
    continueAfterFailure = false
    let environment = ProcessInfo.processInfo.environment
    try XCTSkipUnless((environment["SIMULATOR_DEVICE_NAME"] ?? "").hasPrefix("Loop QA "), "Requires a disposable simulator")
    Walk.begin(name)
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-YabaiLoopbackSession"]
    app.launchEnvironment["YABAI_LOOP_FIXTURE_ID"] = UUID().uuidString
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30))
  }

  private func fixture(_ mode: String) async throws {
    let url = try XCTUnwrap(URL(string: fixtureAddress + "/fixture/" + mode))
    var request = URLRequest(url: url, timeoutInterval: 8)
    request.httpMethod = "POST"
    let (_, response) = try await URLSession.shared.data(for: request)
    XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 200)
  }

  private func named(_ prefix: String) -> XCUIElement {
    app.descendants(matching: .any).matching(
      NSPredicate(format: "label == %@ OR label BEGINSWITH %@", prefix, prefix + ",")
    ).firstMatch
  }

  private func expect(_ prefix: String, timeout: TimeInterval = 20) {
    XCTAssertTrue(named(prefix).waitForExistence(timeout: timeout), "Expected \(prefix)")
  }

  /// Taps a row, scrolling to it when larger text has pushed it off the screen.
  private func open(_ prefix: String) {
    declineSavingPassword()
    let row = named(prefix)
    // An earlier step may have left the page scrolled down.
    if !(row.waitForExistence(timeout: 2) && row.isHittable) {
      for _ in 0..<4 { app.swipeDown(velocity: .fast) }
    }
    var tries = 0
    while !(row.waitForExistence(timeout: tries == 0 ? 12 : 1) && row.isHittable), tries < 8 {
      app.swipeUp(velocity: .slow)
      tries += 1
    }
    XCTAssertTrue(row.isHittable, "Expected \(prefix)")
    row.tap()
  }

  private func shot(_ name: String) {
    RunLoop.current.run(until: Date().addingTimeInterval(0.8))
    declineSavingPassword()
    attachScreen(name)
  }

  /// The page from its top to its end, one picture a screen.
  private func shots(_ name: String, screens: Int = 2) {
    shot(name)
    for index in 1..<screens {
      app.swipeUp()
      shot("\(name)-\(index + 1)")
    }
    app.swipeDown(velocity: .fast)
  }

  private func back() {
    app.navigationBars.buttons.firstMatch.tap()
    RunLoop.current.run(until: Date().addingTimeInterval(0.6))
  }

  private func type(_ text: String, into field: XCUIElement) {
    XCTAssertTrue(field.waitForExistence(timeout: 10))
    field.tap()
    field.typeText(text)
  }

  private func fillForm() {
    let address = app.textFields.element(boundBy: 0)
    XCTAssertTrue(address.waitForExistence(timeout: 15))
    if (address.value as? String)?.hasPrefix("http://127") != true { type(fixtureAddress, into: address) }
    type("reader", into: app.textFields.element(boundBy: app.textFields.count - 1))
    type("fixture", into: app.secureTextFields.firstMatch)
  }

  /// Leaves the keyboard, then taps.
  private func submit(_ label: String) {
    declineSavingPassword()
    app.swipeUp()
    XCTAssertTrue(button(label).wait(for: \.isHittable, toEqual: true, timeout: 10), label)
    button(label).tap()
  }

  func testAddingASource() async throws {
    expect("Not now")
    shot("start")
    open("Kavita")
    expect("Connect")
    shot("connect")
    fillForm()
    shot("connect-typed")
    submit("Connect")
    expect("Cancel")
    attachScreen("connecting")
    expect("Edit details")
    shot("failed")
    button("Edit details").tap()
    XCTAssertTrue(app.secureTextFields.firstMatch.waitForExistence(timeout: 10))
    shot("failed-edit")
    submit("Try again")
    expect("Open library", timeout: 40)
    shot("first-sync")
    expect("Edit details", timeout: 40)
    shot("syncfailed")
    button("Edit details").tap()
    XCTAssertTrue(app.secureTextFields.firstMatch.waitForExistence(timeout: 10))
    shot("syncfailed-edit")
    back()
    expect("Edit details")
    button("Open library").tap()
    expect("Downloads")
    shot("library-first")
    open("Kavita")
    expect("Add a server")
    shot("switcher")
    button("Add a server").tap()
    expect("Grimmory")
    shot("addsource")
    open("Kavita")
    expect("Try again")
    shot("pending")
    try await fixture("slow")
    button("Try again").tap()
    expect("Getting your library")
    shot("connected-running")
    XCTAssertTrue(named("Your library is here").waitForExistence(timeout: 60))
    shot("connected")
  }

  func testImportingAFile() throws {
    open("Not now")
    open("Import a file")
    XCTAssertTrue(button("Browse").waitForExistence(timeout: 30))
    try pick("Damaged")
    expect("Choose another", timeout: 30)
    shot("invalid")
    button("Choose another").tap()
    try pick("Long")
    // The sheet goes by quickly, and the book opens as soon as it is in.
    XCTAssertTrue(app.descendants(matching: .any)["reader-title"].firstMatch.waitForExistence(timeout: 90))
    shot("imported")
  }

  private func pick(_ name: String) throws {
    let file = app.cells.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    if !file.waitForExistence(timeout: 6) {
      if button("Browse").exists { button("Browse").tap() }
      let local = app.descendants(matching: .any)["On My iPhone"].firstMatch
      if local.waitForExistence(timeout: 4) { local.tap() }
    }
    try XCTSkipUnless(file.waitForExistence(timeout: 10), "Requires \(name).cbz in On My iPhone")
    file.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.25)).tap()
    if button("Open").waitForExistence(timeout: 2) { button("Open").tap() }
  }

  /// The Settings tab closes every page at once, also a form with half an address in it. Start with `ready`.
  func testLeavingTheFormByTheTab() {
    open("Kavita")
    fillForm()
    submit("Connect")
    expect("Open library", timeout: 60)
    declineSavingPassword()
    button("Open library").tap()
    expect("Downloads")
    button("loop-dock-settings").tap()
    open("Kavita")
    open("Edit account")
    // Return puts the keyboard away; the tabs are under it.
    type("x\n", into: app.textFields.element(boundBy: 1))
    let tab = button("loop-dock-settings")
    XCTAssertTrue(tab.wait(for: \.isHittable, toEqual: true, timeout: 10))
    tab.tap()
    expect("Theme")
    shot("hub-after-half-an-address")
    XCTAssertFalse(named("Kavita").label.contains("Not connected"), named("Kavita").label)
    open("Kavita")
    expect("Sync now")
    // A licence's text is a second page too.
    tab.tap()
    open("Open-source licenses")
    open("Manrope")
    XCTAssertTrue(named("Theme").waitForNonExistence(timeout: 5))
    // Scrolling down to the licences has made the tab bar small.
    if !tab.exists { app.swipeDown() }
    XCTAssertTrue(tab.wait(for: \.isHittable, toEqual: true, timeout: 10))
    tab.tap()
    expect("Theme")
  }

  /// A queue longer than the screen. Start with `ready`; more titles in the fixture's `SERIES` make it longer.
  func testLongDownloadsList() async throws {
    open("Kavita")
    fillForm()
    submit("Connect")
    expect("Open library", timeout: 60)
    declineSavingPassword()
    button("Open library").tap()
    expect("Downloads")
    let card = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-'")).firstMatch
    XCTAssertTrue(card.waitForExistence(timeout: 20))
    card.press(forDuration: 0.8)
    if !button("Select").waitForExistence(timeout: 3) || !button("Select").isHittable { app.swipeUp() }
    button("Select").tap()
    XCTAssertTrue(button("Select all").waitForExistence(timeout: 10))
    button("Select all").tap()
    try await fixture("paused")
    let download = app.buttons.matching(NSPredicate(format: "label MATCHES 'Download [0-9]+'")).firstMatch
    XCTAssertTrue(download.wait(for: \.isHittable, toEqual: true, timeout: 10))
    download.tap()
    let queue = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Downloads,'")).firstMatch
    XCTAssertTrue(queue.waitForExistence(timeout: 15))
    queue.tap()
    expect("Stop")
    shot("long-queue")
    app.swipeUp()
    shot("long-queue-scrolled")
    for _ in 0..<6 { app.swipeUp(velocity: .fast) }
    shot("long-queue-end")
    try await fixture("ready")
  }

  /// The fixture's passwords live in memory, so a restart leaves the server without one. Start with `empty`.
  func testDisconnectedServer() {
    open("Kavita")
    fillForm()
    submit("Connect")
    expect("Open library", timeout: 40)
    declineSavingPassword()
    button("Open library").tap()
    expect("Downloads")
    app.terminate()
    app.launch()
    expect("Connect", timeout: 30)
    shot("disconnected")
    button("Connect").tap()
    XCTAssertTrue(app.secureTextFields.firstMatch.waitForExistence(timeout: 15))
    shot("disconnected-connect")
  }

  func testSettingsPages() async throws {
    expect("Not now")
    open("Kavita")
    fillForm()
    submit("Connect")
    XCTAssertTrue(named("Your library is here").waitForExistence(timeout: 60))
    shot("connected-ready")
    button("Open library").tap()
    expect("Downloads")
    button("loop-dock-settings").tap()
    if let theme = ProcessInfo.processInfo.environment["LOOP_THEME"] {
      open("Theme")
      open(theme)
      back()
    }
    shots("settings")
    open("Theme")
    shots("themes")
    back()
    open("Grimmory")
    shots("signIn")
    back()
    try await serverPages()
    for (row, scene, screens) in [
      ("Reading progress sync", "synced", 1), ("Filter chips", "chips", 2), ("Tags", "tags", 1), ("Source order", "order", 1),
    ] {
      open(row)
      shots(scene, screens: screens)
      back()
    }
    open("Open-source licenses")
    shot("licenses")
    open("Manrope")
    shot("notice")
    back()
    back()
  }

  private func serverPages() async throws {
    open("Kavita")
    expect("Edit account")
    shots("account")
    open("Edit account")
    expect("Reconnect")
    shots("credentials")
    back()
    open("Reading defaults")
    expect("Local Test")
    shots("defaults")
    back()
    open("Cached covers")
    expect("Preload covers")
    shot("cache-idle")
    open("Preload covers")
    expect("Remove cached covers", timeout: 60)
    shots("cache")
    try await fixture("no-art")
    open("Remove cached covers")
    try await Task.sleep(for: .seconds(2))
    open("Preload covers")
    if named("Retry failed covers").waitForExistence(timeout: 60) { shots("coverfail") }
    back()
    shot("account-coverfail")
    try await fixture("slow")
    open("Sync now")
    expect("Syncing")
    expect("Reading defaults")
    shot("refresh")
    returnAfterSync()
    try await fixture("unreachable")
    open("Sync now")
    expect("Details", timeout: 40)
    shot("account-unreachable")
    expect("Reading defaults")
    try await fixture("ready")
    open("Sync now")
    returnAfterSync()
    XCTAssertFalse(named("Details").exists)
    back()
  }

  /// A sync started in Settings opens the library when it is done, and the dock opens Settings at its start.
  private func returnAfterSync() {
    expect("Downloads", timeout: 40)
    button("loop-dock-settings").tap()
    open("Kavita")
    expect("Sync now")
  }
}
#endif
