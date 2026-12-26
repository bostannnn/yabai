#if targetEnvironment(simulator)
import XCTest

/// Run via ios/scripts/loop-catalog.sh. The Debug seeder only writes an empty catalog.
extension LoopAcceptanceTests {
  @MainActor private func captureCatalog(_ name: String) {
    // The accessibility tree can become available before a sheet finishes animating.
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
    RunLoop.current.run(until: Date().addingTimeInterval(0.65))
    attachScreen(name)
  }

  @MainActor private func catalogTab(_ label: String) -> XCUIElement {
    // The native tab bar can expose only the localized label on iPhone.
    let dock = button("loop-dock-" + label.lowercased())
    return dock.exists ? dock : app.tabBars.buttons[label].firstMatch
  }

  @MainActor private func openCatalog(facets: Bool = false) throws {
    guard ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"]?.hasPrefix("Loop QA ") == true else {
      throw XCTSkip("Use a fresh Loop QA Catalog simulator")
    }
    let ready = XCTDarwinNotificationExpectation(notificationName: "com.example.unifiedreader.syntheticLibraryReady")
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                           "-YabaiSeedSyntheticLibrary", "192", "-YabaiSeedStartOnKavita"]
    if facets { app.launchArguments.append("-YabaiLoopFacetCatalog") }
    app.launch()
    wait(for: [ready], timeout: 120)
    let library = catalogTab("Library")
    XCTAssertTrue(library.waitForExistence(timeout: 20))
    if !library.isSelected { library.tap() }
    XCTAssertTrue(element("Downloads").waitForExistence(timeout: 20), "Requires a populated library")
    if button("Hide shelves").exists { open("Hide shelves") }
    let seed = app.descendants(matching: .any)["library-grid-card-kavita:item:synthetic-1"].firstMatch
    XCTAssertTrue(seed.waitForExistence(timeout: 15), "Requires the disposable Kavita catalog")
  }

  @MainActor func testCatalogSortFromScrolledMenu() throws {
    try openCatalog()
    defer { if button("Show shelves").isHittable { open("Show shelves") } }
    // Scroll well past the lazy row that contains the direct Sort button.
    app.swipeUp()
    app.swipeUp()
    XCTAssertFalse(button("Filters").isHittable)
    let cards = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-'"))
    let anchor = try XCTUnwrap(cards.allElementsBoundByIndex.first { $0.isHittable })
    let identifier = anchor.identifier
    let position = anchor.frame.minY
    open("More options")
    open("Sort and display")
    XCTAssertTrue(element("Cover size").waitForExistence(timeout: 10))
    open("Done")
    let restored = button(identifier)
    XCTAssertTrue(restored.wait(for: \.isHittable, toEqual: true, timeout: 10))
    XCTAssertEqual(restored.frame.minY, position, accuracy: 1)
    open("Back to top")
    XCTAssertTrue(button("Filters").wait(for: \.isHittable, toEqual: true, timeout: 10))
  }

  @MainActor func testCatalogHiddenShelvesStayPut() throws {
    try openCatalog()
    defer { if button("Show shelves").isHittable { open("Show shelves") } }
    let book = button("library-grid-card-kavita:item:synthetic-1")
    XCTAssertTrue(book.wait(for: \.isHittable, toEqual: true, timeout: 10))
    let id = book.identifier
    let original = book.frame
    catalogTab("Journal").tap()
    XCTAssertTrue(catalogTab("Journal").wait(for: \.isSelected, toEqual: true, timeout: 10))
    catalogTab("Library").tap()
    XCTAssertTrue(button("Show shelves").waitForExistence(timeout: 10))
    let sameBook = button(id)
    XCTAssertTrue(sameBook.wait(for: \.isHittable, toEqual: true, timeout: 10))
    XCTAssertEqual(sameBook.frame.minX, original.minX, accuracy: 1)
    XCTAssertEqual(sameBook.frame.minY, original.minY, accuracy: 1)
    open("More options")
    XCTAssertTrue(button("Show Continue reading").waitForExistence(timeout: 10))
    open("Close")
    open("Downloads")
    XCTAssertTrue(element("Nothing in the queue").waitForExistence(timeout: 10))
    open("Browse library")
    XCTAssertTrue(sameBook.wait(for: \.isHittable, toEqual: true, timeout: 10))
    XCTAssertEqual(sameBook.frame.minX, original.minX, accuracy: 1)
    XCTAssertEqual(sameBook.frame.minY, original.minY, accuracy: 1)
  }

  @MainActor func testCatalogDirectBookPageReturnsToTheSameCover() throws {
    try openCatalog()
    defer { if button("Show shelves").isHittable { open("Show shelves") } }
    app.swipeUp()
    let cards = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-'"))
    let card = try XCTUnwrap(cards.allElementsBoundByIndex.first {
      $0.isHittable && $0.frame.midY > app.frame.height * 0.25 && $0.frame.midY < app.frame.height * 0.75
    })
    let original = card.frame
    let identifier = card.identifier
    card.press(forDuration: 0.8)
    open("Book page")
    XCTAssertTrue(button("Close book page").waitForExistence(timeout: 10))
    open("Close book page")
    let restored = button(identifier)
    XCTAssertTrue(restored.wait(for: \.isHittable, toEqual: true, timeout: 10))
    XCTAssertEqual(restored.frame.minX, original.minX, accuracy: 1)
    XCTAssertEqual(restored.frame.minY, original.minY, accuracy: 1)
    if button("Back to top").isHittable { open("Back to top") }
  }

  @MainActor func testCatalogBookDetails() throws {
    try openCatalog()
    defer { if button("Show shelves").isHittable { open("Show shelves") } }
    let long = gridBook("A Natural History")
    XCTAssertTrue(long.waitForExistence(timeout: 10))
    openGridBookActions(long)
    let details = button("Book details")
    let read = button("Read")
    XCTAssertTrue(details.wait(for: \.isHittable, toEqual: true, timeout: 10))
    XCTAssertTrue(read.isHittable)
    XCTAssertLessThanOrEqual(details.frame.maxY, read.frame.minY)
    open("Book details")
    XCTAssertTrue(button("Close book page").waitForExistence(timeout: 10))
    let byline = app.staticTexts["Clara North"].firstMatch
    XCTAssertTrue(byline.waitForExistence(timeout: 10))
    XCTAssertLessThan(byline.frame.maxY, button("book-page-primary").frame.minY)
    captureCatalog("long")
    app.swipeUp()
    captureCatalog("long-scroll")
    open("Close book page")
    openGridBookActions(gridBook())
    open("Book details")
    XCTAssertTrue(button("Close book page").waitForExistence(timeout: 10))
    captureCatalog("missing")
    app.swipeUp()
    XCTAssertTrue(element("More in Northern Passage Chronicles 1").waitForExistence(timeout: 10))
    captureCatalog("about")
    let matches = app.buttons.matching(NSPredicate(format: "label == 'Northern Passage Chronicles 1, Vol. 4'"))
    let volume = try XCTUnwrap(matches.allElementsBoundByIndex.last(where: { $0.isHittable }))
    let originalY = volume.frame.minY
    volume.tap()
    XCTAssertTrue(button("Previous book").waitForExistence(timeout: 10))
    captureCatalog("related")
    open("Previous book")
    XCTAssertTrue(button("Previous book").waitForNonExistence(timeout: 10))
    captureCatalog("related-return")
    let restored = try XCTUnwrap(matches.allElementsBoundByIndex.last(where: { $0.isHittable }))
    XCTAssertEqual(restored.frame.minY, originalY, accuracy: 2)
    open("Close book page")
  }

  @MainActor func testCatalogFacets() throws {
    try openCatalog()
    defer { if button("Show shelves").isHittable { open("Show shelves") } }
    open("Filters")
    XCTAssertTrue(element("Not started").waitForExistence(timeout: 10))
    // The 96 Kavita titles have four genres and 24 series.
    XCTAssertTrue(button("Adventure").waitForExistence(timeout: 10))
    let series = element("Series")
    for _ in 0..<4 where !series.exists || !series.isHittable { app.swipeUp() }
    open("Series")
    let find = app.textFields["Find a series"].firstMatch
    XCTAssertTrue(find.wait(for: \.isHittable, toEqual: true, timeout: 10))
    let rail = element("Jump to a letter")
    XCTAssertTrue(rail.waitForExistence(timeout: 10))
    let done = button("filter-detail-done")
    XCTAssertTrue(done.waitForExistence(timeout: 10))
    captureCatalog("facet")
    find.tap()
    find.typeText("zzzznomatch")
    XCTAssertTrue(element("No matches").waitForExistence(timeout: 10))
    let clear = button("filter-empty-clear")
    XCTAssertTrue(clear.wait(for: \.isHittable, toEqual: true, timeout: 10))
    clear.tap()
    XCTAssertTrue(rail.waitForExistence(timeout: 10))
    XCTAssertTrue(done.wait(for: \.isHittable, toEqual: true, timeout: 10))
    done.tap()
    XCTAssertTrue(done.waitForNonExistence(timeout: 10))
    closeSheet()
    XCTAssertTrue(button("Filters").wait(for: \.isHittable, toEqual: true, timeout: 10))

    let search = catalogTab("Search")
    XCTAssertTrue(search.wait(for: \.isHittable, toEqual: true, timeout: 10))
    search.tap()
    let field = app.textFields["library-search-field"].firstMatch
    XCTAssertTrue(field.wait(for: \.isHittable, toEqual: true, timeout: 10))
    let recent = app.buttons.matching(NSPredicate(format: "value CONTAINS %@", "% read")).firstMatch
    XCTAssertTrue(recent.waitForExistence(timeout: 10))
    field.tap()
    field.typeText("Adventure")
    let genre = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Adventure, Genre · '")).firstMatch
    XCTAssertTrue(genre.wait(for: \.isHittable, toEqual: true, timeout: 10))
    XCTAssertTrue(element("Filter by").exists)
    XCTAssertTrue(element("Books").waitForExistence(timeout: 10))
    captureCatalog("search-genre")
    if app.keyboards.firstMatch.exists {
      genre.swipeUp()
      XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10))
    }
    open("Close search")
    XCTAssertTrue(field.waitForNonExistence(timeout: 10))
  }

  /// Kavita EPUB progress counts chapters, not printed pages. Use the actual
  /// indexed CBZ in Local to exercise a known page count without a server.
  @MainActor func testCatalogZZPageRange() throws {
    launch()
    if element("Kavita").exists {
      open("Kavita")
      open("Local")
    }
    if button("Hide shelves").waitForExistence(timeout: 3) { open("Hide shelves") }
    defer { if button("Show shelves").isHittable { open("Show shelves") } }
    XCTAssertTrue(gridBook("Signal Flags").waitForExistence(timeout: 10))
    openGridBookActions(gridBook("Signal Flags"))
    open("Book details")
    XCTAssertTrue(button("Close book page").waitForExistence(timeout: 10))
    app.swipeUp()
    XCTAssertTrue(element("No description in this file.").waitForExistence(timeout: 10))
    captureCatalog("local-about")
    open("Close book page")
    open("Filters")
    XCTAssertTrue(element("Format").waitForExistence(timeout: 10))
    let range = element("Length")
    for _ in 1...4 {
      if range.exists && range.isHittable { break }
      let start = app.coordinate(withNormalizedOffset: .init(dx: 0.9, dy: 0.76))
      let end = app.coordinate(withNormalizedOffset: .init(dx: 0.9, dy: 0.28))
      start.press(forDuration: 0.1, thenDragTo: end)
    }
    open("Length")
    XCTAssertTrue(element("Done").waitForExistence(timeout: 10))
    captureCatalog("pages")
    let minimum = app.textFields["Minimum"].firstMatch
    XCTAssertTrue(minimum.waitForExistence(timeout: 10))
    minimum.tap()
    minimum.typeText("999")
    // The number pad and the page each have a Done button.
    let finish = app.buttons["filter-detail-done"].firstMatch
    XCTAssertTrue(finish.wait(for: \.isHittable, toEqual: true, timeout: 10))
    finish.tap()
    XCTAssertTrue(element("Show 0 books").waitForExistence(timeout: 10))
    open("Show 0 books")
    XCTAssertTrue(element("Show all titles").waitForExistence(timeout: 10))
    captureCatalog("none")
    open("Show all titles")
    XCTAssertTrue(element("Filters").waitForExistence(timeout: 10))
  }
}

extension LoopAcceptanceTests {
  @MainActor func testCatalogAlphabet() throws {
    try openCatalog()
    defer { if button("Show shelves").isHittable { open("Show shelves") } }
    open("Sort by Last read")
    open("Title")
    if button("Done").exists { open("Done") }
    XCTAssertTrue(element("Filters").waitForExistence(timeout: 10))
    captureCatalog("alpha")
    open("Sort by Title")
    open("Last read")
    if button("Done").exists { open("Done") }
    XCTAssertTrue(element("Filters").waitForExistence(timeout: 10))
  }

  @MainActor func testCatalogTags() throws {
    try openCatalog()
    if button("Show shelves").isHittable { open("Show shelves") }
    let settings = button("loop-dock-settings")
    XCTAssertTrue(settings.waitForExistence(timeout: 10))
    settings.tap()
    open("Tags")
    if element("Kavita").waitForExistence(timeout: 5) { open("Kavita") }
    captureCatalog("tags")
    let entry = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Expeditions'")).firstMatch
    XCTAssertTrue(entry.waitForExistence(timeout: 10))
    entry.tap()
    XCTAssertTrue(element("Tagged books").waitForExistence(timeout: 10))
    captureCatalog("tag")
    open("Done")
    backOrClose()
    catalogTab("Library").tap()
  }
}

extension LoopAcceptanceTests {
  @MainActor func testCatalogReadingStates() throws {
    try openCatalog()
    defer { if button("Show shelves").isHittable { open("Show shelves") } }
    for (state, expected, scene) in [
      ("Not started", "Start reading", "unread"),
      ("Finished", "Read again", "complete")
    ] {
      open("Filters")
      open(state)
      let show = app.buttons.matching(NSPredicate(format: "label MATCHES 'Show [0-9]+ books?'")).firstMatch
      XCTAssertTrue(show.waitForExistence(timeout: 10))
      show.tap()
      XCTAssertTrue(show.waitForNonExistence(timeout: 10))
      openGridBookActions(gridBook())
      open("Book details")
      let read = button("book-page-primary")
      XCTAssertTrue(read.wait(for: \.label, toEqual: expected, timeout: 10))
      captureCatalog(scene)
      open("Close book page")
      open("Filters")
      open("Clear all")
      XCTAssertTrue(element("Clear all").waitForNonExistence(timeout: 10))
      closeSheet()
      XCTAssertTrue(button("Filters").wait(for: \.isHittable, toEqual: true, timeout: 10))
    }
  }
}

extension LoopAcceptanceTests {
  /// Only the generated local books in this dedicated test simulator can change.
  @MainActor func testCatalogZFinishedLocalLibrary() throws {
    try XCTSkipUnless(ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"]?.hasPrefix("Loop QA Catalog ") == true,
                      "The bulk edit requires the disposable catalog script")
    try openCatalog()
    open("Kavita")
    open("Local")
    if button("Hide shelves").waitForExistence(timeout: 3) { open("Hide shelves") }
    let comic = gridBook("Signal Flags")
    XCTAssertTrue(comic.waitForExistence(timeout: 10))
    openGridBookActions(comic)
    open("Book details")
    XCTAssertTrue(button("Close book page").waitForExistence(timeout: 10))
    captureCatalog("comic")
    open("Close book page")
    for title in ["Signal Flags", "Harbour Lights", "Channel Markers"] {
      let action = gridBook(title)
      XCTAssertTrue(action.waitForExistence(timeout: 10))
      openGridBookActions(action)
      XCTAssertTrue(button("Book details").waitForExistence(timeout: 10))
      if element("Mark finished").exists { open("Mark finished") }
      else { open("Close") }
      XCTAssertTrue(button("Book details").waitForNonExistence(timeout: 10))
    }
    open("Show shelves")
    XCTAssertTrue(element("Finished").waitForExistence(timeout: 10))
    XCTAssertTrue(element("In progress").waitForNonExistence(timeout: 10))
    captureCatalog("inactive")
  }
}

/// Run separately on the generated local books in a disposable Catalog simulator.
extension LoopAcceptanceTests {
  @MainActor private func openLocalFixture(_ title: String, launchApp: Bool = true) throws {
    let name = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? ""
    try XCTSkipUnless(name.hasPrefix("Loop QA Catalog "), "Requires the isolated local fixtures")
    if launchApp { launch() }
    if button("Hide shelves").exists { open("Hide shelves") }
    let cover = app.descendants(matching: .any).matching(
      NSPredicate(format: "identifier BEGINSWITH 'library-grid-card-' AND label BEGINSWITH %@", title)
    ).firstMatch
    XCTAssertTrue(cover.waitForExistence(timeout: 12), title)
    cover.tap()
  }

  @MainActor func testRecoveryCatalogFacets() throws {
    try requireRecoveryFixtures()
    try openCatalog(facets: true)
    if button("Show shelves").isHittable { open("Show shelves") }
    button("loop-dock-settings").tap()
    open("Tags")
    if element("Kavita").waitForExistence(timeout: 5) { open("Kavita") }
    let accept = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Accept all'")).firstMatch
    if accept.waitForExistence(timeout: 4) {
      accept.tap()
      XCTAssertTrue(accept.waitForNonExistence(timeout: 12))
    }
    backOrClose()
    catalogTab("Library").tap()
    open("Filters")
    let periods = element("When")
    let places = element("Set in")
    for (facet, scene) in [(places, "place"), (periods, "era")] {
      for _ in 0..<8 where !facet.exists || !facet.isHittable { app.swipeUp() }
      XCTAssertTrue(facet.isHittable, scene)
      facet.tap()
      XCTAssertTrue(button("filter-detail-done").waitForExistence(timeout: 10))
      captureCatalog(scene)
      button("filter-detail-done").tap()
      XCTAssertTrue(button("filter-detail-done").waitForNonExistence(timeout: 10))
    }
    open("Close")
  }

  @MainActor func testRecoveryCatalogNext() throws {
    try requireRecoveryFixtures()
    try openCatalog(facets: true)
    open("Show shelves")
    open("See all")
    let options = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sort and view'")).firstMatch
    XCTAssertTrue(options.waitForExistence(timeout: 10))
    let next = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Up next'")).firstMatch
    XCTAssertTrue(next.waitForExistence(timeout: 10))
    next.tap()
    XCTAssertTrue(next.wait(for: \.isSelected, toEqual: true, timeout: 10))
    XCTAssertFalse(element("Up next is empty").exists)
    captureCatalog("next")
  }

  @MainActor private func requireRecoveryFixtures() throws {
    let env = ProcessInfo.processInfo.environment
    try XCTSkipUnless(env["SIMULATOR_DEVICE_NAME"]?.hasPrefix("Loop QA Catalog ") == true
      && env["LOOP_FILE_FAULTS"] == "1", "Requires the isolated reader recovery fixtures")
  }

  @MainActor private func checkLocalFailure(_ title: String, _ reason: String, _ scene: String) throws {
    try requireRecoveryFixtures()
    if scene == "lost" { try openLocalFixture(title) }
    else {
      launch()
      chooseFixture(title)
    }
    guard element(reason).waitForExistence(timeout: 20) else {
      attachScreen(scene + "-unexpected")
      return XCTFail("Missing reader recovery message: \(reason)")
    }
    XCTAssertTrue(button("Back to library").waitForExistence(timeout: 10))
    XCTAssertTrue(element("Added to Local").waitForNonExistence(timeout: 15))
    captureCatalog(scene)
    open("Back to library")
    XCTAssertTrue(element("Downloads").waitForExistence(timeout: 15))
  }

  @MainActor func testRecoveryLockedPDF() throws {
    try checkLocalFailure("Safe Passage", "Can’t open this PDF", "locked")
  }

  @MainActor func testRecoveryMovedEPUB() throws {
    try checkLocalFailure("Harbour Lights", "File moved or deleted", "lost")
  }

  @MainActor func testRecoveryMissingFactory() throws {
    try requireRecoveryFixtures()
    let ready = XCTDarwinNotificationExpectation(notificationName: "com.example.unifiedreader.syntheticLibraryReady")
    app.launchEnvironment = ["YABAI_JOURNAL_ID": UUID().uuidString, "YABAI_WITHHOLD_EPUB": "1"]
    defer { app.launchEnvironment = [:] }
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-YabaiSeedSyntheticLibrary", "16"]
    app.launch()
    wait(for: [ready], timeout: 45)
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 20))
    try openLocalFixture("Harbour Lights", launchApp: false)
    XCTAssertTrue(element("Unsupported format").waitForExistence(timeout: 20))
    XCTAssertTrue(element("No reader is available for this format. Try a different format.").waitForExistence(timeout: 20))
    XCTAssertTrue(button("Choose another file").exists)
    captureCatalog("unsupported")
    open("Back to library")
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 20))
  }

  @MainActor func testRecoveryPartialOrder() throws {
    try requireRecoveryFixtures()
    launch()
    chooseFixture("Orbit QA")
    XCTAssertTrue(readerElement("comic-reader-viewport").waitForExistence(timeout: 35))
    setReaderBars(visible: true)
    tapReaderControl("reader-back")
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 15))
    importCoastalRoute()
    let missing = app.descendants(matching: .any).matching(
      NSPredicate(format: "label CONTAINS '1 missing'")
    ).firstMatch
    XCTAssertTrue(missing.waitForExistence(timeout: 10))
    RunLoop.current.run(until: Date().addingTimeInterval(4))
    captureCatalog("partial")
  }

  @MainActor private func offlineTranslation(_ mode: String) throws {
    try requireRecoveryFixtures()
    let catalog = XCTDarwinNotificationExpectation(notificationName: "com.example.unifiedreader.syntheticLibraryReady")
    let isolated = XCTDarwinNotificationExpectation(notificationName: "com.example.unifiedreader.offlineTranslationReady")
    app.launchEnvironment = ["YABAI_TRANSLATION_CASE": mode, "YABAI_TRANSLATION_ID": UUID().uuidString]
    defer { app.launchEnvironment = [:] }
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-YabaiSeedSyntheticLibrary", "16"]
    app.launch()
    guard XCTWaiter.wait(for: [catalog, isolated], timeout: 45) == .completed else {
      return XCTFail("The disposable translation engine or local catalog is unavailable")
    }
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 20))
    try openLocalFixture("Harbour Lights", launchApp: false)
    XCTAssertTrue(readerElement("epub-reader-viewport").waitForExistence(timeout: 30))
    XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 25))
    let target = mode == "interrupted" ? "Download" : "Open full"
    for y in [0.35, 0.48, 0.56] {
      app.coordinate(withNormalizedOffset: .init(dx: 0.42, dy: y)).press(forDuration: 1.1)
      if button(target).waitForExistence(timeout: 4) { break }
    }
    guard button(target).exists else {
      attachScreen(mode + "-unexpected")
      return XCTFail("Missing translation action " + target)
    }
    XCTAssertTrue(button(target).wait(for: \.isHittable, toEqual: true, timeout: 5))
    switch mode {
    case "interrupted":
      captureCatalog("offlineModel")
      open("Download")
      XCTAssertTrue(button("Try again").waitForExistence(timeout: 8))
      XCTAssertTrue(element("The download didn't finish. Check the connection and try again.").exists)
      captureCatalog("transfail")
    case "quota":
      XCTAssertTrue(element("DeepL's characters for this month are used up, so this device translated.").exists)
      captureCatalog("fallback")
    default:
      captureCatalog("translate")
      open("Open full")
      captureTranslationHandoff()
    }
  }

  @MainActor private func captureTranslationHandoff() {
    let launch = button("Open in…")
    guard launch.wait(for: \.isHittable, toEqual: true, timeout: 10) else {
      attachScreen("full-unreachable")
      return XCTFail("The translation actions must be visible and tappable")
    }
    captureCatalog("full")
    launch.tap()
    // Both the translation panel and the system selection menu have a Copy button.
    // Require a system activity before capturing. Never invoke a share destination.
    let activity = app.descendants(matching: .any).matching(NSPredicate(
      format: "identifier BEGINSWITH 'com.apple.UIKit.activity.' OR identifier == 'ActivityListView' OR label IN %@",
      ["AirDrop", "Edit Actions…", "Edit Actions", "Add to Quick Note"]
    )).firstMatch
    guard activity.waitForExistence(timeout: 12) else {
      attachScreen("share-unconfirmed")
      return XCTFail("The native share preview did not open")
    }
    captureCatalog("share")
  }

  @MainActor func testRecoveryTranslationInterrupted() throws { try offlineTranslation("interrupted") }
  @MainActor func testRecoveryTranslationQuota() throws { try offlineTranslation("quota") }
  @MainActor func testRecoveryTranslationResult() throws { try offlineTranslation("device") }

  /// Use the device language picker. Never request a download, submit a key or send a share.
  @MainActor func testRecoveryTranslateSelection() throws {
    try openLocalFixture("Harbour Lights")
    XCTAssertTrue(readerElement("epub-reader-viewport").waitForExistence(timeout: 30))
    XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 25))
    // Reruns can restore the final chapter. Keep the system model prompt clear of
    // the reader completion sheet when a selection changes the page position.
    setReaderBars(visible: true)
    let slider = readerElement("reader-page-slider")
    XCTAssertTrue(slider.waitForExistence(timeout: 10))
    slider.coordinate(withNormalizedOffset: .init(dx: 0.6, dy: 0.5))
      .press(forDuration: 0.15, thenDragTo: slider.coordinate(withNormalizedOffset: .init(dx: 0.25, dy: 0.5)))
    RunLoop.current.run(until: Date().addingTimeInterval(1))
    let target = button("To")
    for y in [0.35, 0.48, 0.56] {
      app.coordinate(withNormalizedOffset: .init(dx: 0.42, dy: y)).press(forDuration: 1.1)
      if target.waitForExistence(timeout: 4) || button("Italian").exists { break }
    }
    captureCatalog("selectedWord")
    if target.exists {
      target.tap()
      XCTAssertTrue(element("Translate into").waitForExistence(timeout: 8))
      let search = app.textFields["Find a language"].firstMatch
      XCTAssertTrue(search.waitForExistence(timeout: 8))
      search.tap()
      search.typeText("Italian")
      captureCatalog("languageFilter")
      try XCTSkipUnless(element("Italian").waitForExistence(timeout: 6),
                        "The simulator does not offer Italian through Apple Translation")
      open("Italian")
    }
    let download = button("Download")
    if download.waitForExistence(timeout: 5) {
      XCTAssertFalse(element("Your rating").exists)
      captureCatalog("model")
      open("Not now")
      if button("Close").waitForExistence(timeout: 2) { open("Close") }
      setReaderBars(visible: true)
      tapReaderControl("reader-back")
    } else if button("Try again").waitForExistence(timeout: 4) {
      captureCatalog("transfail")
    } else {
      XCTAssertTrue(button("Open full").waitForExistence(timeout: 10))
      captureCatalog("translate")
      open("Open full")
      captureTranslationHandoff()
    }
  }
}
#endif
