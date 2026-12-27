#if targetEnvironment(simulator)
import XCTest

/// Photographs Lists beside Loop: the drawer, a folder on its way, the page of a list. Needs a library with the lists named
/// here; `LOOP_THEME=Paper` walks in that theme, `LOOP_LISTS=many` expects hundreds of lists.
extension LoopAcceptanceTests {
  @MainActor func testListsLook() {
    begin()
    let many = ProcessInfo.processInfo.environment["LOOP_LISTS"] == "many"
    if many { return drawerOfHundreds() }
    if UIDevice.current.userInterfaceIdiom == .pad { return bothWaysUp() }
    attachScreen("lists" + suffix)
    drag(from: 0.62, to: 0.42)
    attachScreen("listsmid" + suffix)
    drag(from: 0.8, to: 0.3)
    attachScreen("listspiled" + suffix)
    for _ in 0..<5 { app.swipeDown() }
    page("Across the meridian", "list")
    page("Lanterns", "listown")
    page("Read this winter", "listempty")
    page("Finished", "listfinished")
  }

  /// Only an iPad turns outside the readers.
  @MainActor private func bothWaysUp() {
    for (name, side) in [("wide", UIDeviceOrientation.landscapeLeft), ("tall", .portrait)] {
      XCUIDevice.shared.orientation = side
      settle(2)
      attachScreen("lists" + name + suffix)
      folder("Across the meridian").tap()
      settle(2)
      attachScreen("list" + name + suffix)
      if name == "wide" { besideThePile() } else { over() }
      back.tap()
      settle(1.5)
      XCTAssertTrue(folder("Across the meridian").isHittable)
    }
  }

  @MainActor private func besideThePile() {
    let pile = app.descendants(matching: .any).matching(identifier: "library-pile").firstMatch
    let first = pile.value as? String
    for name in ["Back to lists", "More for this list", "Add books", "Glass Meridian"] { XCTAssertTrue(app.buttons[name].firstMatch.isHittable, name) }
    XCTAssertFalse(app.buttons["New list"].exists, "the drawer's line under an open list")
    pile.swipeLeft()
    settle(1.5)
    XCTAssertNotEqual(pile.value as? String, first)
    attachScreen("listturned" + suffix)
    app.buttons["Hide the books in front"].firstMatch.tap()
    settle(1.5)
    attachScreen("listhidden" + suffix)
    app.buttons["Show the books in front"].firstMatch.tap()
    settle(1.5)
    let cover = app.buttons["Glass Meridian"].firstMatch.frame
    app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'More for this list'")).firstMatch.tap()
    settle(0.8)
    app.buttons["Select books"].firstMatch.tap()
    settle(1)
    app.coordinate(withNormalizedOffset: .init(dx: 0.55, dy: 0.45)).tap()
    settle(1)
    attachScreen("listpicked" + suffix)
    XCTAssertEqual(app.buttons["Glass Meridian"].firstMatch.frame, cover, "the covers stay while books are chosen")
    app.buttons["Stop selecting"].firstMatch.tap()
    settle(1)
    app.coordinate(withNormalizedOffset: .init(dx: 0.7, dy: 0.8))
      .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.7, dy: 0.3)))
    settle(1)
    attachScreen("listscrolled" + suffix)
  }

  @MainActor private func over() {
    app.swipeUp(velocity: .slow)
    settle(1)
    attachScreen("listover" + suffix)
    for _ in 0..<3 { app.swipeDown() }
    settle(0.6)
  }

  @MainActor private func drawerOfHundreds() {
    settle(1)
    attachScreen("many" + suffix)
    for _ in 0..<6 { app.swipeUp(velocity: .fast) }
    settle(1.5)
    attachScreen("manymid" + suffix)

    for _ in 0..<12 { app.swipeDown(velocity: .fast) }
    settle(1.5)
    open("Your lists")
    settle(1.5)
    attachScreen("place" + suffix)
  }

  @MainActor private func page(_ name: String, _ picture: String) {
    let card = folder(name)
    for _ in 0..<8 where !(card.exists && card.isHittable) { drag(from: 0.75, to: 0.5) }
    XCTAssertTrue(card.isHittable, name)
    card.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: 0.25)).tap()
    settle(2)
    attachScreen(picture + suffix)
    if picture == "list" {
      drag(from: 0.7, to: 0.56)
      attachScreen("listhalf" + suffix)
    }
    app.swipeUp(velocity: .slow)
    settle(1)
    attachScreen(picture + "scrolled" + suffix)
    for _ in 0..<3 { app.swipeDown() }
    settle(0.6)
    // Back through the edge, as the thumb does it.
    app.coordinate(withNormalizedOffset: .init(dx: 0.002, dy: 0.6))
      .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.85, dy: 0.6)))
    settle(1.5)
    XCTAssertTrue(card.waitForExistence(timeout: 5), "back to the drawer from " + name)
    XCTAssertTrue(card.isHittable, "in the drawer: " + name)
  }

  @MainActor private func folder(_ name: String) -> XCUIElement {
    app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'list-folder-' AND label == %@", name)).firstMatch
  }

  @MainActor private func drag(from: Double, to: Double) {
    app.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: from))
      .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: to)), withVelocity: .slow, thenHoldForDuration: 0.2)
    settle(0.8)
  }

  @MainActor private func begin() {
    XCUIDevice.shared.orientation = .portrait
    launch(returnToLibrary: false)
    let dock = tab("settings", "Settings")
    for _ in 0..<30 where !(dock.exists || button("Not now").exists) { settle(1) }
    if button("Not now").exists { open("Not now"); settle(2) }
    XCTAssertTrue(dock.waitForExistence(timeout: 30))
    dock.tap()
    open("Theme")
    let choice = element(theme)
    for _ in 0..<6 where !(choice.exists && choice.isHittable) { app.swipeUp(velocity: .slow) }
    choice.tap()
    settle(0.5)
    backOrClose()
    tab("lists", "Lists").tap()
    settle(2.5)
    // The last run may have left a list open, and it comes back with the app.
    if back.exists { back.tap(); settle(1.5) }
  }

  @MainActor private var back: XCUIElement {
    app.buttons.matching(NSPredicate(format: "label IN {'Back', 'Back to lists'}")).firstMatch
  }

  @MainActor private func tab(_ id: String, _ label: String) -> XCUIElement {
    app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", "loop-dock-" + id, label)).firstMatch
  }
  private var theme: String { ProcessInfo.processInfo.environment["LOOP_THEME"] ?? "Graphite" }
  private var suffix: String { (UIDevice.current.userInterfaceIdiom == .pad ? "-pad-" : "-phone-") + theme.lowercased() }
  private func settle(_ seconds: Double) { RunLoop.current.run(until: Date().addingTimeInterval(seconds)) }
}
#endif
