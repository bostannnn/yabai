#if targetEnvironment(simulator)
import XCTest

/// Run on a new "Loop Offline …" simulator with the loopback fixture in
/// docs/design/loop-system/implementation/native/acceptance/kavita_fixture.py.
@MainActor
final class LoopOfflineServerTests: XCTestCase {
  override func setUpWithError() throws {
    try super.setUpWithError()
    continueAfterFailure = false
    let name = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? ""
    try XCTSkipUnless(name.hasPrefix("Loop Offline ") || name.hasPrefix("Loop QA "), "Requires a disposable simulator")
    Walk.begin(self.name)
  }

  private func field(_ field: XCUIElement, _ value: String) {
    XCTAssertTrue(field.waitForExistence(timeout: 20))
    field.tap()
    if field.elementType != .secureTextField {
      // The URL keyboard can select a suffix on a second tap. Re-read the
      // control after each delete and never append to a partially erased URL.
      for _ in 0..<4 {
        if value.isEmpty && app.textFields.count == 2 { return }
        let existing = typed(in: field)
        guard !existing.isEmpty else { break }
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.96, dy: 0.5)).tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count + 1))
      }
      if !value.isEmpty { XCTAssertTrue(typed(in: field).isEmpty) }
    }
    if !value.isEmpty { field.typeText(value) }
  }

  /// An empty field reports its example as its value.
  private func typed(in field: XCUIElement) -> String {
    let value = field.value as? String ?? ""
    return value == field.placeholderValue ? "" : value
  }

  private func wait(_ label: String, timeout: TimeInterval = 30) {
    XCTAssertTrue(button(label).waitForExistence(timeout: timeout), "Expected \(label)")
    declineSavingPassword()
  }

  /// iOS offers to save the password some time after the form has gone, and that offer takes the tap.
  private func openLibrary() {
    for _ in 0..<3 {
      declineSavingPassword()
      if button("Open library").exists { button("Open library").tap() }
      if button("Downloads").waitForExistence(timeout: 5) { return }
    }
  }

  private func launch() {
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-YabaiLoopbackSession"]
    app.launchEnvironment["YABAI_LOOP_FIXTURE_ID"] = UUID().uuidString
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30))
  }

  private func signIn(_ source: String = "Kavita") {
    launch()
    wait("Not now")
    attachScreen("start")
    connectFixture(source)
  }

  private func connectFixture(_ source: String, frame: String = "connect") {
    let server = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", source)).firstMatch
    XCTAssertTrue(server.waitForExistence(timeout: 12))
    server.tap()
    wait("Connect")
    let local = fixtureAddress
    let primary = app.textFields.element(boundBy: 0)
    field(primary, local)
    // A build with its own default addresses opens with the backup one filled in.
    if app.textFields.count == 3 { field(app.textFields.element(boundBy: 1), "") }
    wait("Add backup URL", timeout: 6)
    XCTAssertEqual(primary.value as? String, local)
    XCTAssertEqual(app.textFields.count, 2)
    attachScreen(frame)
    field(app.textFields.element(boundBy: 1), "reader")
    field(app.secureTextFields.firstMatch, "fixture")
    XCTAssertEqual(primary.value as? String, local)
    XCTAssertTrue(button("Connect").isEnabled)
    button("Connect").tap()
  }

  func testConnectRetryDownloadAndAccount() {
    signIn()
    wait("Cancel")
    attachScreen("signing-in")
    wait("Try again")
    attachScreen("failed")
    button("Try again").tap()
    wait("Open library", timeout: 50)
    attachScreen("connecting")
    wait("Try again", timeout: 45)
    attachScreen("syncfailed")
    button("Try again").tap()
    XCTAssertTrue(button("Try again").waitForNonExistence(timeout: 15))
    wait("Open library")
    XCTAssertTrue(button("Connect another").waitForExistence(timeout: 30))
    XCTAssertTrue(app.staticTexts["Your library is here"].waitForExistence(timeout: 60))
    attachScreen("connected")
    openLibrary()
    wait("Downloads")
    attachScreen("catalog")
    tab("Journal").tap()
    XCTAssertTrue(app.staticTexts["Your first page awaits"].waitForExistence(timeout: 20))
    wait("Open library")
    attachScreen("newlog")
    openLibrary()
    wait("Downloads")
    // Only the freshly connected, local catalog may receive a download action.
    let item = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-' AND label BEGINSWITH 'Island Notes'")).firstMatch
    XCTAssertTrue(item.waitForExistence(timeout: 20))
    openGridBookActions(item)
    wait("Download")
    button("Download").tap()
    XCTAssertTrue(button("Download").waitForNonExistence(timeout: 10))
    let active = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Downloads,'")).firstMatch
    XCTAssertTrue(active.waitForExistence(timeout: 10))
    attachScreen("active-transfer")
    active.tap()
    if !button("Stop").waitForExistence(timeout: 4) {
      attachScreen("after-queue-tap")
      if !button("Close").exists && active.isHittable { active.tap() }
    }
    guard button("Stop").waitForExistence(timeout: 6) else {
      attachScreen("queue-unavailable")
      if button("Close").exists { button("Close").tap() }
      inspectAccountAndCache()
      XCTFail("No Stop control while first request was held")
      return
    }
    attachScreen("downloads")
    button("Stop").tap()
    wait("Retry", timeout: 45)
    attachScreen("canceled")
    button("Retry").tap()
    wait("Read", timeout: 45)
    attachScreen("downloaded")
    button("Close").tap()
    XCTAssertTrue(button("Close").waitForNonExistence(timeout: 10))
    inspectAccountAndCache()
    inspectSeries()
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

  private func screen(_ name: String) {
    RunLoop.current.run(until: Date().addingTimeInterval(0.55))
    attachScreen(name)
  }

  func testBrowseLibraryFromSeries() {
    signIn()
    XCTAssertTrue(app.staticTexts["Your library is here"].waitForExistence(timeout: 60))
    openLibrary()
    wait("Downloads")
    let series = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-' AND label BEGINSWITH 'Tidal Atlas'")).firstMatch
    showBookPage(series)
    XCTAssertEqual(button("book-page-primary").label, "Show issues")
    button("book-page-primary").tap()
    let issue = app.buttons.matching(NSPredicate(
      format: "identifier BEGINSWITH 'library-grid-card-' AND (label CONTAINS 'Arrival' OR label CONTAINS 'Issue 1')"
    )).firstMatch
    XCTAssertTrue(issue.waitForExistence(timeout: 15))
    // A series' own page has no way to the queue on a phone. Its way back stands in the source's place.
    XCTAssertFalse(button("Downloads").exists)
    screen("series-page")
    let back = button("Back to source library")
    XCTAssertTrue(back.wait(for: \.isHittable, toEqual: true, timeout: 10))
    back.tap()
    XCTAssertTrue(issue.waitForNonExistence(timeout: 10))
    XCTAssertTrue(series.wait(for: \.isHittable, toEqual: true, timeout: 15))
    // The whole library again, where the reader left it: the first books may lie above the screen.
    XCTAssertTrue(gridBook("Small Craft").isHittable)
    screen("browse-library")
  }

  func testLoadingGridPlacement() async throws {
    signIn()
    // The first sync starts with Connect, and the app gives a server five seconds. This test spends them on the way to
    // the library, so it lets them pass and measures in the five seconds after Try again.
    let open = button("Open library")
    if !open.exists { XCTAssertTrue(open.waitForExistence(timeout: 10)) }
    // iOS may offer to save the password as the form leaves, over this button.
    if button("Not Now").waitForExistence(timeout: 1) { declineSavingPassword() }
    open.tap()
    let placeholder = app.descendants(matching: .any)["library-grid-loading"].firstMatch
    let first = app.descendants(matching: .any).matching(
      NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-'")
    ).firstMatch
    let again = button("Try again")
    let silent = Date().addingTimeInterval(25)
    repeat { declineSavingPassword() } while !again.waitForExistence(timeout: 2) && Date() < silent
    // iOS's question can slide in only now, over the button.
    repeat {
      declineSavingPassword()
      if again.exists { again.tap() }
    } while !again.waitForNonExistence(timeout: 1) && Date() < silent
    if !placeholder.exists { XCTAssertTrue(placeholder.waitForExistence(timeout: 3)) }
    XCTAssertEqual(placeholder.label, "Loading books")
    XCTAssertFalse(first.exists)
    // The accessible grid can precede the final frame of the change.
    try await Task.sleep(for: .milliseconds(550))
    let loadingBounds = placeholder.frame
    attachScreen("loading")
    try await fixture("ready")
    // The offer to save the password can also come only now, and then it lies over the grid, also over books already there.
    let deadline = Date().addingTimeInterval(25)
    repeat {
      declineSavingPassword()
    } while !(first.waitForExistence(timeout: 2) && first.wait(for: \.isHittable, toEqual: true, timeout: 2))
      && Date() < deadline
    XCTAssertTrue(first.isHittable)
    XCTAssertFalse(placeholder.exists)
    let id = first.identifier
    let before = first.frame
    XCTAssertFalse(before.isEmpty)
    XCTAssertEqual(loadingBounds.minX, before.minX, accuracy: 1)
    // Nothing is known of an empty library, so it has no header. The first books bring theirs, and the grid starts under it.
    XCTAssertGreaterThanOrEqual(before.minY, loadingBounds.minY - 1)
    attachScreen("grid-ready")
    try await Task.sleep(for: .seconds(2))
    XCTAssertEqual(first.identifier, id)
    let settled = first.frame
    mark("First book bounds at first display \(before), after two seconds \(settled)")
    XCTAssertEqual(before, settled)
    attachScreen("grid-settled")
    let actions = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-' AND label BEGINSWITH 'Island Notes'"))
    openGridBookActions(actions.firstMatch)
    wait("Book details")
    screen("grid-actions")
    button("Book details").tap()
    wait("book-page-primary")
    screen("grid-details")
  }

  func testEmptyAndRefresh() async throws {
    signIn()
    wait("Open library")
    openLibrary()
    wait("Downloads")
    screen("loading")
    XCTAssertTrue(named("No books yet").waitForExistence(timeout: 35))
    screen("vacant")
    tab("Settings").tap()
    openRow("Reading progress sync")
    XCTAssertTrue(named("Everything is uploaded").waitForExistence(timeout: 8))
    screen("synced")
    app.navigationBars.buttons.firstMatch.tap()
    openRow("Kavita")
    try await fixture("slow-no-art")
    openRow("Sync now")
    XCTAssertTrue(named("Syncing").waitForExistence(timeout: 30))
    screen("refresh")
    let book = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-' AND label BEGINSWITH 'Island Notes'")).firstMatch
    XCTAssertTrue(book.waitForExistence(timeout: 45))
    screen("updated-catalog")
    tab("Settings").tap()
    if !named("Edit account").waitForExistence(timeout: 2) { openRow("Kavita") }
    XCTAssertTrue(named("Sync now").waitForExistence(timeout: 30))
    openRow("Cached covers")
    wait("Preload covers")
    button("Preload covers").tap()
    if button("Retry failed covers").waitForExistence(timeout: 55) { screen("coverfail") }
    else { screen("cache-result") }
    leavePage("Preload covers")
    try await fixture("ready")
    try await browseServerLists()
  }

  func testMagicShelf() {
    signIn("Grimmory")
    XCTAssertTrue(app.staticTexts["Your library is here"].waitForExistence(timeout: 60))
    openLibrary()
    wait("Downloads")
    tab("Lists").tap()
    let place = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Grimmory'")).firstMatch
    XCTAssertTrue(place.waitForExistence(timeout: 15))
    screen("grimmory-home")
    place.tap()
    let magic = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Short crossings'")).firstMatch
    XCTAssertTrue(magic.waitForExistence(timeout: 15))
    screen("grimmory-lists")
    magic.tap()
    wait("Filters")
    screen("magic")
  }

  func testEmptyArchive() async throws {
    try await openFailedDownload(mode: "no-pages", heading: "No readable pages", scene: "nopages")
  }

  func testDamagedDownload() async throws {
    try await openFailedDownload(mode: "bad-file", heading: "Download damaged", scene: "broken")
  }

  private func openFailedDownload(mode: String, heading: String, scene: String) async throws {
    signIn()
    XCTAssertTrue(app.staticTexts["Your library is here"].waitForExistence(timeout: 60))
    openLibrary()
    wait("Downloads")
    let actions = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-' AND label BEGINSWITH 'Island Notes'")).firstMatch
    XCTAssertTrue(actions.waitForExistence(timeout: 15))
    try await fixture(mode)
    openGridBookActions(actions)
    wait("Download")
    button("Download").tap()
    XCTAssertTrue(button("Download").waitForNonExistence(timeout: 10))
    let queue = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Downloads'")).firstMatch
    XCTAssertTrue(queue.waitForExistence(timeout: 12))
    queue.tap()
    wait("Read")
    screen("archived")
    button("Read").tap()
    XCTAssertTrue(named(heading).waitForExistence(timeout: 18))
    screen(scene)
    try await fixture("ready")
    wait("Download again")
    button("Download again").tap()
    XCTAssertTrue(named(heading).waitForNonExistence(timeout: 20))
  }

  /// Remove download deletes the file at once. Undo asks the server for it again.
  func testRemoveDownloadAndUndo() async throws {
    signIn()
    XCTAssertTrue(app.staticTexts["Your library is here"].waitForExistence(timeout: 60))
    openLibrary()
    wait("Downloads")
    let card = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-' AND label BEGINSWITH 'Island Notes'")).firstMatch
    XCTAssertTrue(card.waitForExistence(timeout: 20))
    openGridBookActions(card)
    wait("Download")
    button("Download").tap()
    XCTAssertTrue(button("Download").waitForNonExistence(timeout: 10))

    try await removeDownload(card)
    screen("removed")
    let undo = button("Undo")
    XCTAssertTrue(undo.waitForExistence(timeout: 5))
    undo.tap()
    screen("undone")
    try await removeDownload(card)

    openGridBookActions(card)
    wait("Download")
    XCTAssertFalse(button("Remove download").exists)
    screen("offers-download")
  }

  /// Waits until the cover says the book is on the device; the menu of a held cover doesn't change while it is open.
  private func removeDownload(_ card: XCUIElement) async throws {
    let downloaded = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value CONTAINS 'Downloaded'"), object: card)
    XCTAssertEqual(XCTWaiter.wait(for: [downloaded], timeout: 45), .completed)
    screen("on-device")
    declineSavingPassword()
    card.press(forDuration: 0.8)
    let remove = button("Remove download")
    XCTAssertTrue(remove.waitForExistence(timeout: 10))
    remove.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap()
    let message = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Removed the download of Island Notes'")).firstMatch
    XCTAssertTrue(message.waitForExistence(timeout: 10))
  }

  func testInterruptedTransfer() async throws {
    signIn()
    XCTAssertTrue(app.staticTexts["Your library is here"].waitForExistence(timeout: 60))
    openLibrary()
    wait("Downloads")
    openGridBookActions(gridBook("Island Notes"))
    wait("Download")
    try await fixture("partial")
    button("Download").tap()
    XCTAssertTrue(button("Download").waitForNonExistence(timeout: 10))
    let active = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Downloads,'")).firstMatch
    XCTAssertTrue(active.wait(for: \.isHittable, toEqual: true, timeout: 8))
    // The 8 KiB prefix of this 13,219-byte archive is the first reported chunk.
    // The button should announce its own progress and remain the only target.
    let progress = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Downloads,' AND value == %@", "62%"))
    XCTAssertTrue(progress.firstMatch.waitForExistence(timeout: 5))
    let rings = app.otherElements.matching(NSPredicate(format: "label == 'Progress'")).allElementsBoundByIndex
    let overlaps = rings.map(\.frame).filter { $0.intersects(active.frame) }
    mark("Downloads \(active.frame) value \(active.value ?? "") overlapping progress targets \(overlaps)")
    screen("transfer-toolbar")
    active.tap()
    wait("Stop", timeout: 5)
    screen("transfer-running")
    wait("Retry", timeout: 60)
    XCTAssertFalse(button("Read").exists)
    screen("transfer-broken")
    try await fixture("ready")
    button("Retry").tap()
    wait("Read", timeout: 45)
    XCTAssertFalse(button("Retry").exists)
    screen("transfer-ready")
    // Disable the server before opening to rule out remote page fallback.
    try await fixture("unreachable")
    button("Read").tap()
    checkOfflineComic(page: 1)
    tapReaderControl("reader-page-preview-2")
    checkOfflineComic(page: 2)
    screen("transfer-read")
    XCUIDevice.shared.press(.home)
    XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
    app.terminate()
    app.launch()
    checkOfflineComic(page: 2)
    screen("transfer-relaunch")
    XCTAssertTrue(overlaps.isEmpty, "A second progress target overlapped Downloads at \(overlaps)")
  }

  func testRelaunchDuringTransfer() async throws {
    signIn()
    XCTAssertTrue(app.staticTexts["Your library is here"].waitForExistence(timeout: 60))
    openLibrary()
    wait("Downloads")
    openGridBookActions(gridBook("Island Notes"))
    wait("Download")
    try await fixture("hold-transfer")
    button("Download").tap()
    XCTAssertTrue(button("Download").waitForNonExistence(timeout: 10))
    let active = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Downloads,' AND value == %@", "62%")).firstMatch
    XCTAssertTrue(active.wait(for: \.isHittable, toEqual: true, timeout: 12))
    active.tap()
    wait("Stop")
    XCTAssertFalse(button("Read").exists)
    screen("resume-running")
    app.terminate()
    XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))
    try await fixture("ready")
    mark("Restarting fixture \(app.launchEnvironment["YABAI_LOOP_FIXTURE_ID"] ?? "")")
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30))
    screen("resume-launch")
    openRow("Downloads")
    wait("Close")
    let waiting = app.descendants(matching: .any).matching(
      NSPredicate(format: "label BEGINSWITH 'Island Notes' AND value CONTAINS 'Waiting for Kavita'"))
    XCTAssertTrue(waiting.firstMatch.waitForExistence(timeout: 12))
    XCTAssertEqual(waiting.count, 1)
    XCTAssertFalse(button("Read").exists)
    screen("resume-queue")
    // The simulator-only fixture has an in-memory credential store. Reconnect
    // through the real form without adding another download to the queue.
    button("Close").tap()
    XCTAssertTrue(button("Close").waitForNonExistence(timeout: 10))
    openRow("Kavita")
    openRow("Add a server")
    XCTAssertTrue(named("Add a source").waitForExistence(timeout: 15))
    connectFixture("Kavita", frame: "resume-reconnect")
    XCTAssertTrue(app.staticTexts["Your library is here"].waitForExistence(timeout: 60))
    openLibrary()
    openRow("Downloads")
    wait("Read", timeout: 30)
    XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == 'Read'")).count, 1)
    screen("resume-ready")
    try await fixture("unreachable")
    button("Read").tap()
    checkOfflineComic(page: 1)
    tapReaderControl("reader-page-preview-2")
    checkOfflineComic(page: 2)
    screen("resume-read")
  }

  private func checkOfflineComic(page: Int) {
    XCTAssertTrue(readerElement("comic-reader-viewport").waitForExistence(timeout: 30))
    XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 30))
    setReaderBars(visible: true)
    XCTAssertTrue(readerElement("reader-title").label.contains("Island Notes"))
    let slider = readerElement("reader-page-slider")
    XCTAssertTrue(slider.waitForExistence(timeout: 10))
    let position = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "value == %@", "Page \(page) of 4"), object: slider)
    wait(for: [position], timeout: 10)
  }

  func testStopping() async throws {
    app.launchEnvironment["YABAI_LOOP_HOLD_STOP"] = "1"
    defer { app.launchEnvironment.removeValue(forKey: "YABAI_LOOP_HOLD_STOP") }
    signIn()
    XCTAssertTrue(app.staticTexts["Your library is here"].waitForExistence(timeout: 60))
    openLibrary()
    wait("Downloads")
    let item = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-' AND label BEGINSWITH 'Island Notes'")).firstMatch
    XCTAssertTrue(item.waitForExistence(timeout: 20))
    openGridBookActions(item)
    wait("Download")
    try await fixture("paused")
    button("Download").tap()
    XCTAssertTrue(button("Download").waitForNonExistence(timeout: 10))
    let active = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Downloads,'")).firstMatch
    XCTAssertTrue(active.waitForExistence(timeout: 10))
    active.tap()
    wait("Stop")
    let running = app.descendants(matching: .any).matching(NSPredicate(format: "value CONTAINS 'Downloading'")).firstMatch
    XCTAssertTrue(running.waitForExistence(timeout: 12))
    button("Stop").tap()
    let stopping = app.descendants(matching: .any).matching(
      NSPredicate(format: "value CONTAINS 'Stopping after this file'")).firstMatch
    XCTAssertTrue(stopping.waitForExistence(timeout: 5))
    XCTAssertFalse(button("Stop").exists)
    screen("stopping")
    wait("Retry", timeout: 45)
    try await fixture("ready")
  }

  func testRemoteReaderFailures() async throws {
    signIn()
    XCTAssertTrue(app.staticTexts["Your library is here"].waitForExistence(timeout: 60))
    openLibrary()
    wait("Downloads")
    try await remoteBookFailure("Island Notes", "expired", "Sign in again", "signedout")
    try await remoteBookFailure("Small Craft", "unreachable", "Server unavailable", "timeout")
  }

  private func remoteBookFailure(_ book: String, _ mode: String, _ heading: String, _ scene: String) async throws {
    let actions = gridBook(book)
    showBookPage(actions)
    try await fixture(mode)
    button("book-page-primary").tap()
    XCTAssertTrue(named(heading).waitForExistence(timeout: 16))
    if scene == "signedout" {
      XCTAssertTrue(button("Reconnect").isHittable)
      XCTAssertFalse(button("Try again").exists)
    }
    screen(scene)
    try await fixture("ready")
    if scene == "timeout" {
      button("Try again").tap()
      XCTAssertTrue(readerElement("epub-reader-viewport").waitForExistence(timeout: 30))
      XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 30))
      XCTAssertTrue(app.descendants(matching: .any).matching(
        NSPredicate(format: "label CONTAINS 'Early ferry'")).firstMatch.waitForExistence(timeout: 20))
      screen("reopened")
      return
    }
    button("Reconnect").tap()
    XCTAssertTrue(app.secureTextFields.firstMatch.waitForExistence(timeout: 10))
    XCTAssertTrue(named("Sign in with the account you use on your server.").exists)
    XCTAssertFalse(button("Open library").exists)
    button("Back").tap()
    XCTAssertTrue(app.secureTextFields.firstMatch.waitForNonExistence(timeout: 10))
    if button("Close book page").exists { button("Close book page").tap() }
    wait("Downloads")
  }

  func testPendingProgress() async throws {
    signIn()
    XCTAssertTrue(app.staticTexts["Your library is here"].waitForExistence(timeout: 60))
    openLibrary()
    wait("Downloads")
    let actions = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-' AND label BEGINSWITH 'Island Notes'")).firstMatch
    showBookPage(actions)
    try await fixture("unreachable")
    wait("Mark finished")
    button("Mark finished").tap()
    screen("marked")
    if button("Close book page").exists { button("Close book page").tap() }
    // Messages lie over the dock while they are up: this one, then the one about the lost upload.
    XCTAssertTrue(app.staticTexts["Marked as finished"].waitForNonExistence(timeout: 12))
    XCTAssertTrue(button("Retry").waitForNonExistence(timeout: 20))
    wait("loop-dock-settings")
    tab("Settings").tap()
    openRow("Reading progress sync")
    screen("sync")
    wait("Retry now")
  }

  func testFirstSyncInterrupted() async throws {
    signIn()
    wait("Try again", timeout: 50)
    openLibrary()
    XCTAssertTrue(named("Can't reach Kavita").waitForExistence(timeout: 20))
    screen("unreachable")
    tab("Settings").tap()
    openRow("Kavita")
    openRow("Edit account")
    // A half-typed address never stays on as the server's own.
    let address = app.textFields.element(boundBy: 1)
    XCTAssertTrue(address.waitForExistence(timeout: 20))
    address.tap()
    address.typeText("9")
    leavePage("Reconnect")
    XCTAssertTrue(named("Edit account").label.contains(fixtureAddress.dropFirst("http://".count) + ","), named("Edit account").label)
    wait("loop-dock-library")
    tab("Library").tap()
    openRow("Kavita")
    wait("Add a server")
    button("Add a server").tap()
    openRow("Kavita")
    wait("Sync now")
    XCTAssertTrue(named("Your first sync").waitForExistence(timeout: 10))
    screen("pending")
    wait("Edit details")
    button("Edit details").tap()
    XCTAssertTrue(app.secureTextFields.firstMatch.waitForExistence(timeout: 10))
    screen("pending-edit")
    let half = app.textFields.element(boundBy: 0)
    half.tap()
    half.typeText("9")
    wait("Cancel")
    button("Cancel").tap()
    wait("Sync now")
    try await fixture("ready")
    button("Sync now").tap()
    XCTAssertTrue(named("Your library is here").waitForExistence(timeout: 40))
  }

  func testRejectedListWrite() async throws {
    signIn()
    XCTAssertTrue(app.staticTexts["Your library is here"].waitForExistence(timeout: 60))
    openLibrary()
    wait("Downloads")
    tab("Lists").tap()
    openRow("Kavita")
    let reading = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Harbor crossing'")).firstMatch
    XCTAssertTrue(reading.waitForExistence(timeout: 15))
    reading.tap()
    wait("More for this list")
    button("More for this list").tap()
    wait("Edit")
    button("Edit").tap()
    let name = app.textFields.firstMatch
    field(name, "Return voyage")
    try await fixture("write-failed")
    wait("Done")
    button("Done").tap()
    let toast = app.descendants(matching: .any).matching(
      NSPredicate(format: "label CONTAINS %@ OR label CONTAINS %@", "nothing changed", "didn't save")).firstMatch
    let visible = toast.waitForExistence(timeout: 3)
    if visible {
      let done = button("Done")
      XCTAssertTrue(done.isHittable)
      XCTAssertLessThanOrEqual(toast.frame.maxY, done.frame.minY)
    }
    screen("shelferror")
    XCTAssertTrue(visible)
    XCTAssertEqual(name.value as? String, "Return voyage")
  }

  func testOfflineQueueAndRetry() async throws {
    signIn()
    XCTAssertTrue(app.staticTexts["Your library is here"].waitForExistence(timeout: 60))
    openLibrary()
    wait("Downloads")
    let actions = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-' AND label BEGINSWITH 'Island Notes'")).firstMatch
    XCTAssertTrue(actions.waitForExistence(timeout: 15))
    tab("Settings").tap()
    openRow("Kavita")
    XCTAssertTrue(named("Sync now").waitForExistence(timeout: 30))
    try await fixture("unreachable")
    openRow("Sync now")
    screen("connection-result")
    XCTAssertTrue(named("Sync now").waitForExistence(timeout: 45))
    tab("Library").tap()
    let retry = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Kavita connection is offline'")).firstMatch
    XCTAssertTrue(retry.waitForExistence(timeout: 12))
    screen("offline")
    openGridBookActions(actions)
    wait("Download")
    button("Download").tap()
    XCTAssertTrue(button("Download").waitForNonExistence(timeout: 10))
    let queue = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Downloads'")).firstMatch
    XCTAssertTrue(queue.waitForExistence(timeout: 12))
    queue.tap()
    wait("Close")
    let waiting = app.descendants(matching: .any).matching(
      NSPredicate(format: "label BEGINSWITH 'Island Notes' AND value CONTAINS 'Waiting for Kavita'")).firstMatch
    screen(waiting.waitForExistence(timeout: 8) ? "waiting" : "queue-result")
    button("Close").tap()
    XCTAssertTrue(button("Close").waitForNonExistence(timeout: 10))
    try await fixture("checking")
    retry.tap()
    screen("checking")
    try await fixture("ready")
    XCTAssertTrue(named("Kavita connection is checking").waitForNonExistence(timeout: 30))
    XCTAssertFalse(retry.exists)
    screen("restored")
    // Started again with the server out of reach: the catalog on the phone can still be searched.
    try await fixture("unreachable")
    app.terminate()
    app.launch()
    let search = button("library-search")
    XCTAssertTrue(search.wait(for: \.isHittable, toEqual: true, timeout: 30))
    search.tap()
    let words = app.textFields["library-search-field"].firstMatch
    XCTAssertTrue(words.wait(for: \.isHittable, toEqual: true, timeout: 10))
    words.typeText("Island")
    let found = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Island Notes'")).firstMatch
    XCTAssertTrue(found.wait(for: \.isHittable, toEqual: true, timeout: 10))
    screen("search-offline")
  }

  private func browseServerLists() async throws {
    tab("Lists").tap()
    let place = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Kavita,'")).firstMatch
    guard place.waitForExistence(timeout: 15) else { screen("lists-home"); return }
    place.tap()
    let reading = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Harbor crossing'")).firstMatch
    _ = reading.waitForExistence(timeout: 12)
    screen("place-lists")
    // The dock lies over the second list.
    if reading.exists, reading.frame.midY > app.frame.height * 0.75 { app.swipeUp(velocity: .slow) }
    if reading.exists {
      reading.tap()
      XCTAssertTrue(button("Back").wait(for: \.isHittable, toEqual: true, timeout: 8))
      screen("serverlist")
      button("Back").tap()
    }
    let shared = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Coastal paths'")).firstMatch
    if shared.waitForExistence(timeout: 6) {
      shared.tap()
      screen("shared")
    }
  }

  func testSeriesCompletion() {
    signIn()
    XCTAssertTrue(app.staticTexts["Your library is here"].waitForExistence(timeout: 60))
    openLibrary()
    wait("Downloads")
    inspectSeries()
    button("book-page-primary").tap()
    let first = app.buttons.matching(
      NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-' AND (label CONTAINS 'Arrival' OR label CONTAINS 'Issue 1')")
    ).firstMatch
    showBookPage(first)
    XCTAssertEqual(button("book-page-primary").label, "Start reading")
    XCTAssertTrue(named("A journey through the islands.").waitForExistence(timeout: 8))
    XCTAssertTrue(named("Travel").exists)
    XCTAssertTrue(named("Coastal").exists)
    XCTAssertTrue(button("book-page-primary").isHittable)
    screen("about")
    app.swipeUp()
    screen("related")
    button("book-page-primary").tap()
    XCTAssertTrue(readerElement("comic-reader-viewport").waitForExistence(timeout: 30))
    XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 30))
    setReaderBars(visible: true)
    let slider = readerElement("reader-page-slider")
    XCTAssertTrue(slider.waitForExistence(timeout: 10))
    slider.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: 0.5))
      .press(forDuration: 0.15, thenDragTo: slider.coordinate(withNormalizedOffset: .init(dx: 0.998, dy: 0.5)))
    XCTAssertFalse(named("Your rating").waitForExistence(timeout: 3))
    tapAt(0.90, 0.5, "advance")
    XCTAssertTrue(named("Your rating").waitForExistence(timeout: 10))
    XCTAssertTrue(named("Review").waitForExistence(timeout: 10))
    XCTAssertTrue(named("Connected services can sync reviews.").waitForExistence(timeout: 10))
    wait("Read next", timeout: 12)
    screen("end")
    button("Read next").tap()
    XCTAssertTrue(button("Read next").waitForNonExistence(timeout: 12))
    XCTAssertTrue(readerElement("comic-reader-viewport").waitForExistence(timeout: 30))
    XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 30))
    setReaderBars(visible: true)
    let next = readerElement("reader-title")
    XCTAssertTrue(next.waitForExistence(timeout: 12))
    XCTAssertTrue(next.label.contains("Headlands"), next.label)
    screen("next-issue")
    // Out of the book, then out of the series. The app closes a page after it has slid away, and it must stay away.
    swipeBack()
    XCTAssertTrue(readerElement("comic-reader-viewport").waitForNonExistence(timeout: 10))
    XCTAssertTrue(button("Back to source library").wait(for: \.isHittable, toEqual: true, timeout: 10))
    XCTAssertFalse(readerElement("comic-reader-viewport").waitForExistence(timeout: 3))
    swipeBack()
    XCTAssertTrue(button("Back to source library").waitForNonExistence(timeout: 10))
    XCTAssertTrue(button("Downloads").wait(for: \.isHittable, toEqual: true, timeout: 10))
    XCTAssertFalse(button("Back to source library").waitForExistence(timeout: 3))
    screen("swiped-back")
  }

  private func inspectSeries() {
    wait("loop-dock-library")
    tab("Library").tap()
    let series = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-' AND label BEGINSWITH 'Tidal Atlas'")).firstMatch
    showBookPage(series)
    XCTAssertEqual(button("book-page-primary").label, "Show issues")
    attachScreen("series-empty")
    button("book-page-primary").tap()
    let issue = app.buttons.matching(
      NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-' AND (label CONTAINS 'Arrival' OR label CONTAINS 'Issue 1')")
    ).firstMatch
    XCTAssertTrue(issue.waitForExistence(timeout: 12))
    attachScreen("issues")
    showBookPage(issue)
    XCTAssertEqual(button("book-page-primary").label, "Start reading")
    attachScreen("unread")
    wait("Download")
    button("Download").tap()
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'On device'")).firstMatch
      .waitForExistence(timeout: 25))
    XCTAssertTrue(button("book-page-primary").isHittable)
    attachScreen("comic")
    button("Close book page").tap()
    XCTAssertTrue(button("Close book page").waitForNonExistence(timeout: 12))
    button("Back to source library").tap()
    showBookPage(series)
    XCTAssertTrue(app.staticTexts["1 of 3 issues on device"].waitForExistence(timeout: 10))
    XCTAssertTrue(button("book-page-primary").isHittable)
    attachScreen("series")
  }

  private func showBookPage(_ actions: XCUIElement) {
    XCTAssertTrue(actions.waitForExistence(timeout: 15))
    openGridBookActions(actions)
    wait("Book details")
    button("Book details").tap()
    wait("book-page-primary")
  }

  private func openRow(_ prefix: String) {
    let row = app.descendants(matching: .any).matching(
      NSPredicate(format: "label == %@ OR label BEGINSWITH %@", prefix, prefix + ",")
    ).firstMatch
    XCTAssertTrue(row.waitForExistence(timeout: 20), "Expected " + prefix)
    declineSavingPassword()
    row.tap()
  }

  func testReadingDefaults() {
    signIn()
    XCTAssertTrue(app.staticTexts["Your library is here"].waitForExistence(timeout: 60))
    openLibrary()
    wait("Downloads")
    inspectAccountAndCache()
  }

  /// Back from a page a server's page opened; `mark` is a button only that page has.
  private func leavePage(_ mark: String) {
    app.navigationBars.buttons.firstMatch.tap()
    XCTAssertTrue(button(mark).waitForNonExistence(timeout: 10))
    XCTAssertTrue(named("Edit account").waitForExistence(timeout: 10))
  }

  private func inspectAccountAndCache() {
    wait("loop-dock-settings")
    tab("Settings").tap()
    openRow("Kavita")
    XCTAssertTrue(named("Edit account").waitForExistence(timeout: 20))
    screen("account")
    openRow("Edit account")
    wait("Reconnect")
    screen("credentials")
    leavePage("Reconnect")
    openRow("Cached covers")
    wait("Preload covers")
    screen("cache")
    leavePage("Preload covers")
    openRow("Reading defaults")
    XCTAssertTrue(named("Local Test").waitForExistence(timeout: 10))
    screen("defaults")
    app.navigationBars.buttons.firstMatch.tap()
    XCTAssertTrue(named("Edit account").waitForExistence(timeout: 10))
  }
}
#endif
