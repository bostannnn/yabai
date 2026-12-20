#if targetEnvironment(simulator)
import UIKit
import XCTest

extension LoopAcceptanceTests {
  /// Each run uses its own synthetic catalog, including three local documents.
  @MainActor private func startAccessibilityCatalog(
    id: UUID = UUID(), textSize: UIContentSizeCategory? = nil, monochrome: Bool = false
  ) throws {
    try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone)
    try XCTSkipUnless(ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"]?.hasPrefix("Loop QA Catalog ") == true)
    let ready = XCTDarwinNotificationExpectation(notificationName: "com.example.unifiedreader.syntheticLibraryReady")
    app.launchEnvironment = ["YABAI_JOURNAL_ID": id.uuidString]
    defer { app.launchEnvironment = [:] }
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-YabaiSeedSyntheticLibrary", "16"]
    if monochrome { app.launchArguments.append("-YabaiMonochromeWalk") }
    if let textSize { app.launchArguments += ["-UIPreferredContentSizeCategoryName", textSize.rawValue] }
    app.launch()
    wait(for: [ready], timeout: 60)
    XCTAssertTrue(button("loop-dock-library").wait(for: \.isHittable, toEqual: true, timeout: 25))
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 20))
    if button("Show shelves").exists { open("Show shelves") }
    RunLoop.current.run(until: Date().addingTimeInterval(1))
  }

  @MainActor func testLibraryCommands() throws {
    try startAccessibilityCatalog()
    try checkLibraryCommands("standard")
  }

  @MainActor func testLibraryShelfAndGrid() throws {
    try startAccessibilityCatalog()
    let shelf = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'In progress'")).firstMatch
    XCTAssertTrue(shelf.wait(for: \.isSelected, toEqual: true, timeout: 10))
    XCTAssertTrue(shelf.label.contains("3"))
    attachScreen("phase134-home")
    app.swipeUp()
    let last = gridBook("Channel Markers")
    XCTAssertTrue(last.wait(for: \.isHittable, toEqual: true, timeout: 10))
    attachScreen("phase134-grid")
    let grid = app.buttons.matching(NSPredicate(
      format: "identifier BEGINSWITH 'library-grid-card-' AND label == 'Harbour Lights'"
    )).firstMatch
    XCTAssertTrue(grid.wait(for: \.isHittable, toEqual: true, timeout: 10))
    grid.press(forDuration: 0.8)
    XCTAssertTrue(element("Book page").waitForExistence(timeout: 10))
    XCTAssertTrue(button("Book actions").wait(for: \.isHittable, toEqual: true, timeout: 10))
    attachScreen("phase134-context")
    app.coordinate(withNormalizedOffset: .init(dx: 0.04, dy: 0.1)).tap()
    XCTAssertTrue(element("Book page").waitForNonExistence(timeout: 10))
    app.swipeDown()
    XCTAssertTrue(button("See all").wait(for: \.isHittable, toEqual: true, timeout: 10))
    open("See all")
    let options = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sort and view'")).firstMatch
    XCTAssertTrue(options.wait(for: \.isHittable, toEqual: true, timeout: 15))
    RunLoop.current.run(until: Date().addingTimeInterval(2))
    attachScreen("phase134-see-all")
  }

  @MainActor func testLibraryGridDensities() throws {
    try startAccessibilityCatalog()
    open("Hide shelves")
    let grid = app.buttons.matching(NSPredicate(
      format: "identifier BEGINSWITH 'library-grid-card-' AND label == 'Signal Flags'"
    )).firstMatch
    for size in ["Tiny", "Medium", "Large", "Huge", "Small"] {
      open("More options")
      open("Sort and display")
      XCTAssertTrue(button(size).wait(for: \.isHittable, toEqual: true, timeout: 10))
      button(size).tap()
      XCTAssertTrue(button(size).wait(for: \.isSelected, toEqual: true, timeout: 10))
      open("Done")
      XCTAssertTrue(button("Done").waitForNonExistence(timeout: 10))
      XCTAssertTrue(grid.wait(for: \.isHittable, toEqual: true, timeout: 10))
      XCTAssertFalse(button("Book actions, Signal Flags").exists)
      attachScreen("phase134-density-" + size)
    }
  }

  @MainActor func testShelfBrowserLargeType() throws {
    try startAccessibilityCatalog(textSize: .accessibilityExtraLarge)
    open("See all")
    let options = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sort and view'")).firstMatch
    XCTAssertTrue(options.wait(for: \.isHittable, toEqual: true, timeout: 15))
    RunLoop.current.run(until: Date().addingTimeInterval(2))
    attachScreen("phase134-see-all-large")
  }

  @MainActor func testLibraryControlStates() throws {
    try startAccessibilityCatalog()
    open("More options")
    XCTAssertTrue(element("Import a file").waitForExistence(timeout: 10))
    attachScreen("controls-menu-open")
    open("Close")
    open("Filters")
    XCTAssertTrue(button("Close").wait(for: \.isHittable, toEqual: true, timeout: 10))
    attachScreen("controls-filters")
    open("Close")
    open("Hide shelves")
    let card = gridBook("Signal Flags")
    openGridBookActions(card)
    XCTAssertTrue(button("Book details").waitForExistence(timeout: 10))
    attachScreen("controls-actions")
    open("Close")
    open("More options")
    open("Select books")
    XCTAssertTrue(card.wait(for: \.isHittable, toEqual: true, timeout: 10))
    card.tap()
    XCTAssertTrue(card.wait(for: \.isSelected, toEqual: true, timeout: 10))
    attachScreen("controls-selected")
  }

  @MainActor func testLibraryCommandsLarge() throws {
    try startAccessibilityCatalog(textSize: .accessibilityExtraLarge)
    try checkLibraryCommands("large")
  }

  @MainActor private func checkLibraryCommands(_ size: String) throws {
    let hide = button("Hide shelves")
    XCTAssertTrue(hide.waitForExistence(timeout: 10))
    let original = hide.frame
    attachScreen("controls-" + size + "-home")
    hide.tap()
    let show = button("Show shelves")
    XCTAssertTrue(show.wait(for: \.isHittable, toEqual: true, timeout: 10))
    XCTAssertEqual(original.midX, show.frame.midX, accuracy: 1)
    XCTAssertEqual(original.midY, show.frame.midY, accuracy: 1)
    XCTAssertGreaterThanOrEqual(show.frame.width, 44)
    attachScreen("controls-" + size + "-hidden")
    open("More options")
    XCTAssertTrue(element("Import a file").waitForExistence(timeout: 10))
    XCTAssertFalse(element("Refresh library").exists)
    attachScreen("controls-" + size + "-menu")
    open("Sort and display")
    XCTAssertTrue(element("Cover size").waitForExistence(timeout: 10))
    attachScreen("controls-" + size + "-sort")
    open("Done")
    open("Show shelves")
    XCTAssertTrue(hide.waitForExistence(timeout: 10))
  }

  @MainActor func testLoopLibraryLaunch() throws {
    try measureLibraryLaunch(waitUntilResponsive: true, capture: "library-launch")
  }

  @MainActor func testLoopLibraryFirstFrame() throws {
    try measureLibraryLaunch(waitUntilResponsive: false, capture: "library-first-frame")
  }

  // Keep the seeding and interaction checks identical across both launch metrics.
  // The screenshot is taken after the interaction checks, outside the measurement.
  @MainActor private func measureLibraryLaunch(waitUntilResponsive: Bool, capture: String) throws {
    let id = UUID()
    try startAccessibilityCatalog(id: id)
    app.launchEnvironment = ["YABAI_JOURNAL_ID": id.uuidString]
    defer { app.launchEnvironment = [:] }
    let options = XCTMeasureOptions()
    options.iterationCount = 3
    let application = app
    measure(metrics: [XCTApplicationLaunchMetric(waitUntilResponsive: waitUntilResponsive)], options: options) {
      application.launch()
      let action = application.descendants(matching: .any).matching(
        NSPredicate(format: "label == 'Continue' OR label BEGINSWITH 'Continue, Signal Flags'")
      ).firstMatch
      XCTAssertTrue(action.wait(for: \.isHittable, toEqual: true, timeout: 25))
      XCTAssertTrue(application.buttons["loop-dock-library"].firstMatch.isSelected)
    }
    attachScreen(capture)
  }

  @MainActor func testAccessibilityCatalog() throws {
    try startAccessibilityCatalog()
    dumpTree("library")
    try audit("library")
    for route in ["lists", "journal", "settings"] {
      let tab = button("loop-dock-" + route)
      XCTAssertTrue(tab.isHittable)
      tab.tap()
      XCTAssertTrue(tab.wait(for: \.isSelected, toEqual: true, timeout: 10))
      try audit(route)
    }
  }

  @MainActor func testNativePhoneDock() throws {
    try startAccessibilityCatalog()
    let bar = app.tabBars.firstMatch
    XCTAssertTrue(bar.waitForExistence(timeout: 10))
    attachScreen("glass-library")
    dumpTree("glass-library")
    for tab in ["Library", "Lists", "Journal", "Settings"] {
      let item = bar.buttons["loop-dock-" + tab.lowercased()].firstMatch
      XCTAssertTrue(item.wait(for: \.isHittable, toEqual: true, timeout: 10), tab)
      XCTAssertEqual(item.label, tab)
      if tab != "Library" { item.tap() }
      XCTAssertTrue(item.wait(for: \.isSelected, toEqual: true, timeout: 10), tab)
      if tab == "Journal" { attachScreen("glass-journal") }
    }
    button("loop-dock-library").tap()
    let field = app.textFields["library-search-field"].firstMatch
    for visit in 1...2 {
      let search = button("loop-dock-search")
      XCTAssertTrue(search.wait(for: \.isHittable, toEqual: true, timeout: 10))
      search.tap()
      XCTAssertTrue(field.wait(for: \.isHittable, toEqual: true, timeout: 10))
      attachScreen("glass-search-\(visit)")
      open("Close search")
      XCTAssertTrue(field.waitForNonExistence(timeout: 10))
      XCTAssertTrue(button("loop-dock-library").wait(for: \.isSelected, toEqual: true, timeout: 10))
    }
  }

  @MainActor private func auditCompactDownloads(_ screen: String) throws {
    // Keep UIKit's clipping report reproducible for the scaled compact detent.
    // Standard walks measure individual frames and run the full audit after expansion.
    if ProcessInfo.processInfo.environment["LOOP_AUDIT_SCALED_CLIPPING"] == "1" {
      try audit(screen)
    } else {
      try app.performAccessibilityAudit(for: [.sufficientElementDescription, .trait, .hitRegion])
    }
  }

  @MainActor private var downloadsLabels: [XCUIElement] {
    [
      app.staticTexts["Downloads"].firstMatch,
      app.staticTexts["Nothing in the queue"].firstMatch,
      app.staticTexts["Download a book from its details to read it offline."].firstMatch,
      button("Browse library"),
    ]
  }

  /// Measure the actual presentation at every supported text size. Compare
  /// the compact label bounds with the unscaled expanded sheet on the same device.
  @MainActor func testDownloadsTextSizes() throws {
    try XCTSkipUnless(ProcessInfo.processInfo.environment["LOOP_DOWNLOAD_SIZES"] == "1")
    let sizes: [UIContentSizeCategory] = [
      .extraSmall, .small, .medium, .large, .extraLarge, .extraExtraLarge, .extraExtraExtraLarge,
      .accessibilityMedium, .accessibilityLarge, .accessibilityExtraLarge,
      .accessibilityExtraExtraLarge, .accessibilityExtraExtraExtraLarge,
    ]
    for (index, size) in sizes.enumerated() {
      try startAccessibilityCatalog(textSize: size)
      open("Downloads")
      let browse = button("Browse library")
      XCTAssertTrue(browse.wait(for: \.isHittable, toEqual: true, timeout: 12))
      RunLoop.current.run(until: Date().addingTimeInterval(0.9))
      let close = button("Close")
      let labels = downloadsLabels
      let original = labels.map { $0.frame }
      let screen = app.frame
      XCTAssertTrue(close.isHittable)
      XCTAssertLessThan(original[0].maxX, close.frame.minX)
      XCTAssertEqual(original[0].midY, close.frame.midY, accuracy: 2)
      XCTAssertGreaterThanOrEqual(original[3].height, 44)
      XCTAssertGreaterThanOrEqual(screen.maxY - original[3].maxY, 20)
      for (i, frame) in original.enumerated() {
        XCTAssertFalse(frame.isEmpty)
        XCTAssertTrue(screen.contains(frame))
        if i > 0 { XCTAssertLessThan(original[i - 1].maxY, frame.minY) }
      }
      print("Downloads size \(index) \(size.rawValue) \(original)")
      attachScreen("downloads-size-\(index)")
      if !size.isAccessibilityCategory {
        let grabber = app.coordinate(withNormalizedOffset: .zero)
          .withOffset(.init(dx: screen.midX, dy: close.frame.minY - 5))
        grabber.press(forDuration: 0.2, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.09)))
        XCTAssertLessThan(close.frame.midY, screen.height * 0.4)
        let scale = original[0].height / labels[0].frame.height
        XCTAssertTrue((0.9...1).contains(scale))
        for (frame, label) in zip(original, labels) {
          XCTAssertEqual(frame.width, label.frame.width * scale, accuracy: 1, label.label)
          XCTAssertEqual(frame.height, label.frame.height * scale, accuracy: 1, label.label)
        }
      }
      try audit("size-\(index)")
      open("Browse library")
      XCTAssertTrue(button("Downloads").wait(for: \.isHittable, toEqual: true, timeout: 10))
    }
  }

  @MainActor func testAccessibilitySheets() throws {
    try startAccessibilityCatalog()
    open("Downloads")
    XCTAssertTrue(button("Close").waitForExistence(timeout: 10))
    let browse = button("Browse library")
    XCTAssertTrue(browse.wait(for: \.isHittable, toEqual: true, timeout: 10))
    RunLoop.current.run(until: Date().addingTimeInterval(0.9))
    attachScreen("downloads-medium")
    let labels = downloadsLabels
    let medium = labels.map { $0.frame }
    let close = button("Close")
    XCTAssertGreaterThan(close.frame.midY, app.frame.height * 0.55)
    XCTAssertLessThan(app.frame.maxY - browse.frame.maxY, app.frame.height * 0.1)
    let grabber = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0))
      .withOffset(.init(dx: 0, dy: close.frame.minY - 5))
    grabber.press(forDuration: 0.2, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.09)))
    XCTAssertLessThan(close.frame.midY, app.frame.height * 0.4)
    XCTAssertEqual(labels[0].frame.midY, close.frame.midY, accuracy: 2)
    let scale = medium[0].height / labels[0].frame.height
    XCTAssertTrue((0.9...1).contains(scale))
    for (frame, label) in zip(medium, labels) {
      let expanded = label.frame
      if ProcessInfo.processInfo.environment["LOOP_AUDIT_SCALED_CLIPPING"] == "1" {
        print("Downloads \(label.label) compact \(frame), expanded \(expanded), scale \(scale)")
      }
      XCTAssertTrue(app.frame.contains(frame), label.label)
      XCTAssertEqual(frame.height, expanded.height * scale, accuracy: 1, label.label)
      XCTAssertEqual(frame.width, expanded.width * scale, accuracy: 1, label.label)
    }
    try audit("downloads")
    open("Close")
    // Audit each detent on a separate presentation. Auditing the same header
    // twice across a drag can reuse the previous presentation's AX frame.
    XCTAssertTrue(browse.waitForNonExistence(timeout: 10))
    open("Downloads")
    XCTAssertTrue(browse.wait(for: \.isHittable, toEqual: true, timeout: 10))
    RunLoop.current.run(until: Date().addingTimeInterval(0.9))
    XCTAssertEqual(labels[0].frame.minY, medium[0].minY, accuracy: 2)
    try auditCompactDownloads("downloads-compact")
    open("Close")
    XCTAssertTrue(browse.waitForNonExistence(timeout: 10))
    let filters = button("Filters")
    for _ in 0..<4 where !filters.isHittable { app.swipeUp() }
    XCTAssertTrue(filters.isHittable)
    filters.tap()
    XCTAssertTrue(element("Not started").waitForExistence(timeout: 10))
    try audit("filters")
    open("Close")
    XCTAssertTrue(element("Not started").waitForNonExistence(timeout: 10))
    XCTAssertTrue(button("Hide shelves").exists)
    let actions = element("Book actions")
    // The dock can be fully hidden by either scroll above.
    let dock = app.tabBars.firstMatch
    func bottomEdge() -> CGFloat { dock.exists ? dock.frame.minY : app.frame.maxY }
    dumpTree("library-dock")
    for _ in 0..<4 where !actions.isHittable || actions.frame.maxY > bottomEdge() {
      app.swipeUp()
    }
    XCTAssertTrue(actions.isHittable)
    XCTAssertGreaterThanOrEqual(actions.frame.width, 44)
    XCTAssertGreaterThanOrEqual(actions.frame.height, 44)
    XCTAssertLessThanOrEqual(actions.frame.maxY, bottomEdge())
    let up = button("library-back-to-top")
    if up.exists {
      XCTAssertLessThanOrEqual(up.frame.maxY, bottomEdge())
      for _ in 0..<2 where actions.frame.maxY > up.frame.minY { app.swipeUp() }
      XCTAssertLessThanOrEqual(actions.frame.maxY, up.frame.minY)
    }
    attachScreen("library-last-row")
    actions.tap()
    open("Book details")
    XCTAssertTrue(button("book-page-primary").wait(for: \.isHittable, toEqual: true, timeout: 10))
    try audit("book")
  }

  @MainActor func testDownloadsLargeText() throws {
    let id = UUID()
    try startAccessibilityCatalog(id: id)
    open("Downloads")
    XCTAssertTrue(button("Browse library").wait(for: \.isHittable, toEqual: true, timeout: 10))
    let initialHeights = downloadsLabels.map { $0.frame.height }
    app.launchEnvironment = ["YABAI_JOURNAL_ID": id.uuidString]
    defer { app.launchEnvironment = [:]; app.launchArguments = [] }
    app.launchArguments += ["-UIPreferredContentSizeCategoryName", UIContentSizeCategory.accessibilityLarge.rawValue]
    app.launch()
    open("Downloads")
    let browse = button("Browse library")
    XCTAssertTrue(browse.wait(for: \.isHittable, toEqual: true, timeout: 15))
    RunLoop.current.run(until: Date().addingTimeInterval(0.9))
    attachScreen("downloads-large-text")
    let close = button("Close").frame
    let header = downloadsLabels[0].frame
    XCTAssertLessThan(close.midY, app.frame.height * 0.4)
    XCTAssertLessThan(header.maxX, close.minX)
    XCTAssertEqual(header.midY, close.midY, accuracy: 2)
    XCTAssertGreaterThan(header.height, initialHeights[0] * 1.25)
    var previousBottom = app.frame.minY
    for (height, label) in zip(initialHeights, downloadsLabels) {
      let frame = label.frame
      XCTAssertTrue(app.frame.contains(frame), label.label)
      XCTAssertGreaterThan(frame.minY, previousBottom, label.label)
      XCTAssertGreaterThan(frame.height, height, label.label)
      previousBottom = frame.maxY
    }
    XCTAssertGreaterThan(downloadsLabels[1].frame.height, initialHeights[1] * 1.25)
    try audit("downloads-large-text")
    browse.tap()
    XCTAssertTrue(button("Downloads").wait(for: \.isHittable, toEqual: true, timeout: 10))
  }

  @MainActor func testDownloadsMaximumText() throws {
    try startAccessibilityCatalog(textSize: .accessibilityExtraExtraExtraLarge)
    checkMaximumDownloads(firstVisit: true)
    try audit("downloads-maximum-text")
    open("Browse library")
    XCTAssertTrue(button("Downloads").wait(for: \.isHittable, toEqual: true, timeout: 10))
    checkMaximumDownloads(firstVisit: false)
    open("Close")
    XCTAssertTrue(button("Downloads").wait(for: \.isHittable, toEqual: true, timeout: 10))
  }

  @MainActor private func checkMaximumDownloads(firstVisit: Bool) {
    open("Downloads")
    let close = button("Close")
    XCTAssertTrue(close.wait(for: \.isHittable, toEqual: true, timeout: 10))
    let header = downloadsLabels[0].frame
    XCTAssertGreaterThan(header.height, 60)
    XCTAssertLessThan(header.height, 100, "Downloads should fit on a single line")
    XCTAssertLessThan(header.maxX, close.frame.minX)
    if firstVisit { attachScreen("downloads-maximum-top") }
    let browse = button("Browse library")
    // The third-generation SE has a physical Home button. Require the full
    // 20-point content inset there and preserve the gesture-area check elsewhere.
    let isSE = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] == "iPhone14,6"
    let bottomLimit = app.frame.maxY - (isSE ? 20 : 32)
    let initialY = browse.frame.minY
    for _ in 0..<4 {
      if browse.isHittable && browse.frame.maxY <= bottomLimit { break }
      app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.8))
        .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.4)))
    }
    XCTAssertTrue(browse.isHittable)
    XCTAssertTrue(app.frame.contains(browse.frame))
    XCTAssertLessThanOrEqual(browse.frame.maxY, bottomLimit, "Keep Browse clear of the lower edge")
    if isSE { XCTAssertLessThan(browse.frame.minY, initialY, "Exercise scrolling on the SE") }
    print("Maximum Downloads bottom clearance: \(app.frame.maxY - browse.frame.maxY)")
    XCTAssertGreaterThan(browse.frame.minY, header.maxY)
    XCTAssertEqual(downloadsLabels[0].frame.midY, header.midY, accuracy: 2)
    XCTAssertTrue(close.isHittable)
    attachScreen(firstVisit ? "downloads-maximum-browse" : "downloads-maximum-return")
  }

  @MainActor func testAccessibilityReader() throws {
    try startAccessibilityCatalog()
    open("Continue")
    XCTAssertTrue(readerElement("comic-reader-viewport").waitForExistence(timeout: 30))
    XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 30))
    setReaderBars(visible: true)
    let slider = readerElement("reader-page-slider")
    XCTAssertTrue(slider.waitForExistence(timeout: 10))
    XCTAssertEqual(slider.label, "Reading position")
    XCTAssertEqual(slider.value as? String, "Page 12 of 40")
    try audit("reader")
  }

  @MainActor func testAccessibilityContents() throws {
    try startAccessibilityCatalog()
    let cover = readerElement("library-shelf-card-document-f60b1a8c")
    if !cover.exists && element("In progress").exists { open("In progress") }
    XCTAssertTrue(cover.wait(for: \.isHittable, toEqual: true, timeout: 15))
    cover.tap()
    XCTAssertTrue(readerElement("epub-reader-viewport").waitForExistence(timeout: 40))
    XCTAssertTrue(readerElement("reader-opening").waitForNonExistence(timeout: 30))
    setReaderBars(visible: true)
    tapReaderControl("reader-contents")
    let header = readerElement("epub-contents-book")
    XCTAssertTrue(header.waitForExistence(timeout: 10))
    XCTAssertTrue(header.label.contains("Harbour Lights"), header.label)
    XCTAssertTrue(header.label.contains("Chapter 3 of 8"), header.label)
    let expand = button("Expand panel")
    XCTAssertTrue(expand.waitForExistence(timeout: 10))
    // Fractional panel origins can round a 44 pt hit target down by a few ULPs.
    XCTAssertGreaterThanOrEqual(expand.frame.height, 44 - 0.0001)
    XCTAssertTrue(readerElement("reader-back").waitForNonExistence(timeout: 5))
    try audit("chapters")
    expand.tap()
    XCTAssertTrue(button("Collapse panel").waitForExistence(timeout: 10))
    button("Collapse panel").tap()
    XCTAssertTrue(expand.waitForExistence(timeout: 10))
    tapReaderControl("epub-toc-sheet-close")
    XCTAssertTrue(header.waitForNonExistence(timeout: 10))
    XCTAssertTrue(readerElement("reader-back").waitForExistence(timeout: 10))
  }

  @MainActor func testReadingDetailsReturn() throws {
    try startAccessibilityCatalog()
    let details = button("Details")
    XCTAssertTrue(details.wait(for: \.isHittable, toEqual: true, timeout: 10))
    let start = details.frame
    attachScreen("origin")
    details.tap()
    let close = button("Close book page")
    XCTAssertTrue(close.wait(for: \.isHittable, toEqual: true, timeout: 10))
    XCTAssertTrue(element("Signal Flags").waitForExistence(timeout: 10))
    attachScreen("expanded")
    close.tap()
    XCTAssertTrue(close.waitForNonExistence(timeout: 10))
    XCTAssertTrue(details.wait(for: \.isHittable, toEqual: true, timeout: 10))
    XCTAssertEqual(details.frame.midY, start.midY, accuracy: 1)
    attachScreen("returned")
  }

  @MainActor func testReadingHeaderWalk() throws {
    try startAccessibilityCatalog(monochrome: true)
    let resume = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Continue, Signal Flags'")).firstMatch
    XCTAssertTrue(resume.waitForExistence(timeout: 10))
    let source = button("Downloads")
    let original = source.frame
    let bar = app.tabBars.firstMatch
    XCTAssertTrue(bar.waitForExistence(timeout: 5))
    let originalBar = bar.frame
    attachScreen("banner-start")
    RunLoop.current.run(until: Date().addingTimeInterval(1.7))
    attachScreen("banner-later")
    // Begin between the shelf and the commands. Cross the dock's 24pt threshold
    // without flinging the shorter header or the first grid row past the sample.
    let start = app.coordinate(withNormalizedOffset: .init(dx: 0.6, dy: 0.72))
    start.press(forDuration: 0.1, thenDragTo: start.withOffset(.init(dx: 0, dy: -52)),
                withVelocity: .init(rawValue: 125), thenHoldForDuration: 0.8)
    XCTAssertTrue(source.isHittable)
    XCTAssertEqual(original.midY, source.frame.midY, accuracy: 1)
    XCTAssertLessThan(resume.frame.minY, original.maxY)
    XCTAssertGreaterThan(resume.frame.maxY, original.maxY)
    XCTAssertTrue(bar.waitForNonExistence(timeout: 5))
    XCTAssertFalse(button("loop-dock-search").exists)
    attachScreen("banner-partial")
    try assertLibraryUnderDock(originalBar)
    app.swipeUp()
    XCTAssertTrue(source.isHittable)
    attachScreen("banner-away")
    XCTAssertFalse(bar.exists)
    let last = gridBook("Channel Markers")
    XCTAssertTrue(last.wait(for: \.isHittable, toEqual: true, timeout: 5))
    XCTAssertLessThanOrEqual(last.frame.maxY, button("library-back-to-top").frame.minY)
    app.swipeDown()
    let journal = button("loop-dock-journal")
    XCTAssertTrue(journal.wait(for: \.isHittable, toEqual: true, timeout: 10))
    XCTAssertTrue(button("loop-dock-library").isSelected)
    XCTAssertTrue(button("loop-dock-search").isHittable)
    attachScreen("banner-returned")
    journal.tap()
    XCTAssertTrue(button("loop-dock-journal").wait(for: \.isSelected, toEqual: true, timeout: 10))
    attachScreen("journal-start")
    RunLoop.current.run(until: Date().addingTimeInterval(1.7))
    attachScreen("journal-later")
    let chart = app.descendants(matching: .any).matching(
      NSPredicate(format: "label BEGINSWITH 'Mostly ' OR label == 'Spread across the day'")).firstMatch
    XCTAssertTrue(chart.waitForExistence(timeout: 8))
    chart.coordinate(withNormalizedOffset: .init(dx: 0.28, dy: 0.6)).tap()
    XCTAssertTrue((chart.value as? String)?.hasPrefix("06:00") == true, String(describing: chart.value))
    chart.coordinate(withNormalizedOffset: .init(dx: 0.28, dy: 0.6)).press(forDuration: 0.15,
      thenDragTo: chart.coordinate(withNormalizedOffset: .init(dx: 0.77, dy: 0.60)))
    XCTAssertTrue((chart.value as? String)?.hasPrefix("18:00") == true, String(describing: chart.value))
    attachScreen("journal-scrub")
  }

  // The grid can report a full-height frame even when its parent clips the rendered
  // books at the tab bar. Sample the jacket where the full bar used to be.
  @MainActor private func assertLibraryUnderDock(_ dock: CGRect) throws {
    let jacket = app.buttons.matching(NSPredicate(
      format: "identifier BEGINSWITH 'library-grid-card-' AND label == 'Harbour Lights'"
    )).firstMatch
    XCTAssertTrue(jacket.waitForExistence(timeout: 5))
    let frame = jacket.frame
    let cover = CGRect(origin: frame.origin, size: .init(width: frame.width, height: frame.width * 1.5))
    let overlap = cover.intersection(dock)
    XCTAssertFalse(overlap.isEmpty, "The partial scroll should place a book behind the dock")
    guard !overlap.isEmpty else { return }
    let image = try XCTUnwrap(XCUIScreen.main.screenshot().image.cgImage)
    let scale = CGFloat(image.width) / app.frame.width
    let patch = try XCTUnwrap(image.cropping(to: CGRect(
      x: overlap.midX * scale - 5, y: overlap.midY * scale - 5, width: 10, height: 10
    )))
    let sample = try XCTUnwrap(CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    sample.draw(patch, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    let pixel = try XCTUnwrap(sample.data?.assumingMemoryBound(to: UInt8.self))
    XCTAssertGreaterThan(Int(pixel[0]) - Int(pixel[1]), 20, "Library cover clipped above the dock")
  }

  @MainActor func testAccessibilityMotion() throws {
    try startAccessibilityCatalog()
    try checkSystemMotion()
  }

  @MainActor private func tapSettingsSwitch(_ toggle: XCUIElement) {
    // Settings exposes the full row as a switch. Only the trailing thumb toggles it.
    let target = toggle.coordinate(withNormalizedOffset: .init(dx: 1, dy: 0.5))
    target.withOffset(.init(dx: -min(40, toggle.frame.width / 2), dy: 0)).tap()
  }

  @MainActor private func dismissVoiceOverIntroduction(timeout: TimeInterval) -> Bool {
    let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    let alert = springboard.alerts["VoiceOver Gestures"].firstMatch
    guard alert.waitForExistence(timeout: timeout) else { return false }
    let ok = alert.buttons["OK"].firstMatch
    attachScreen("voiceover-introduction")
    ok.tap()
    if !alert.waitForNonExistence(timeout: 2), ok.exists { ok.doubleTap() }
    XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
    return true
  }

  @MainActor private func restoreVoiceOverOff(_ toggle: XCUIElement) {
    // Let VoiceOver finish announcing the newly active window before selecting
    // the switch. With VoiceOver enabled, the first touch only moves focus.
    RunLoop.current.run(until: Date().addingTimeInterval(2))
    guard toggle.value as? String == "1" else { return }
    // A simulator reboot may leave the switch on before the speech service
    // starts. Use the actual thumb so an ordinary tap also works in that state.
    let thumb = toggle.coordinate(withNormalizedOffset: .init(dx: 1, dy: 0.5))
      .withOffset(.init(dx: -min(40, toggle.frame.width / 2), dy: 0))
    for _ in 0..<2 where toggle.value as? String == "1" {
      thumb.tap()
      RunLoop.current.run(until: Date().addingTimeInterval(1))
      if toggle.value as? String == "1" && UIAccessibility.isVoiceOverRunning {
        thumb.doubleTap()
        RunLoop.current.run(until: Date().addingTimeInterval(2))
      }
    }
    XCTAssertEqual(toggle.value as? String, "0")
  }

  @MainActor private func openVoiceOverSettings(_ settings: XCUIApplication) -> XCUIElement {
    settings.activate()
    let toggle = settings.switches["VoiceOver"].firstMatch
    if toggle.waitForExistence(timeout: 2) { return toggle }
    func select(_ row: XCUIElement) {
      XCTAssertTrue(row.waitForExistence(timeout: 15))
      if !row.isHittable { settings.swipeUp() }
      row.tap()
      if UIAccessibility.isVoiceOverRunning {
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        if row.exists { row.doubleTap() }
      }
    }
    let voiceOver = settings.staticTexts["VoiceOver"].firstMatch
    if !voiceOver.exists {
      let access = settings.staticTexts["Accessibility"].firstMatch
      if !access.exists { settings.launch() }
      select(access)
    }
    select(voiceOver)
    XCTAssertTrue(toggle.waitForExistence(timeout: 10))
    return toggle
  }

  /// Explicit recovery only for a QA simulator interrupted after turning speech on.
  @MainActor func testRestoreInterruptedVoiceOver() throws {
    let environment = ProcessInfo.processInfo.environment
    try XCTSkipUnless(environment["LOOP_RESTORE_VOICEOVER"] == "1"
      && environment["SIMULATOR_DEVICE_NAME"]?.hasPrefix("Loop QA Catalog ") == true)
    _ = dismissVoiceOverIntroduction(timeout: 1)
    let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
    let toggle = openVoiceOverSettings(settings)
    restoreVoiceOverOff(toggle)
    XCTAssertEqual(toggle.value as? String, "0")
    attachScreen("voiceover-restored")
  }

  /// A switch in Settings alone is insufficient evidence that the simulator runs VoiceOver.
  @MainActor func testAccessibilityVoiceOverAvailability() throws {
    try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone)
    try XCTSkipUnless(ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"]?.hasPrefix("Loop QA Catalog ") == true)
    // A prior interrupted first launch may have left VoiceOver on and this system alert up.
    let interrupted = dismissVoiceOverIntroduction(timeout: 1)
    try startAccessibilityCatalog()
    let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
    let toggle = openVoiceOverSettings(settings)
    attachScreen("voiceover-availability")
    try XCTSkipUnless(toggle.isEnabled, "VoiceOver switch unavailable on this simulator")
    let original = try XCTUnwrap(interrupted ? "0" : toggle.value as? String)
    continueAfterFailure = true
    defer {
      _ = dismissVoiceOverIntroduction(timeout: 1)
      _ = openVoiceOverSettings(settings)
      if original == "0" { restoreVoiceOverOff(toggle) }
      XCTAssertEqual(toggle.value as? String, original)
      attachScreen("voiceover-restored")
      continueAfterFailure = false
    }
    if toggle.value as? String == "0" {
      tapSettingsSwitch(toggle)
      _ = dismissVoiceOverIntroduction(timeout: 5)
    }
    attachScreen("voiceover-response")
    try XCTSkipUnless(UIAccessibility.isVoiceOverRunning, "VoiceOver is not running on this simulator")
    XCTAssertEqual(toggle.value as? String, "1")
    app.activate()
    XCTAssertTrue(button("Downloads").waitForExistence(timeout: 15))
    if ProcessInfo.processInfo.environment["LOOP_VOICEOVER_ROTOR"] == "1" {
      checkHeadingNavigation()
      return
    }
    for step in 0...3 {
      if step > 0 { app.swipeRight() }
      RunLoop.current.run(until: Date().addingTimeInterval(1))
      XCTAssertTrue(UIAccessibility.isVoiceOverRunning)
      attachScreen("voiceover-library-\(step)")
    }
    try checkVoiceOverDownloads()
  }

  @MainActor private func checkHeadingNavigation() {
    // The overlay disappears before rotate returns. Only swipe after the host
    // has read Headings on this turn, since other modes change speech settings.
    RunLoop.current.run(until: Date().addingTimeInterval(1))
    attachScreen("rotor-start")
    for step in 1...7 {
      let found = XCTDarwinNotificationExpectation(
        notificationName: "com.example.unifiedreader.rotorHeadings.\(step)")
      print("WALK rotor turn \(step)")
      app.rotate(.pi / 4, withVelocity: 2)
      print("WALK rotor ready \(step)")
      guard XCTWaiter.wait(for: [found], timeout: 4) == .completed else { continue }
      for direction in ["continue", "next", "previous"] {
        guard UIAccessibility.isVoiceOverRunning else { return XCTFail("VoiceOver stopped") }
        if direction == "previous" { app.swipeUp() } else { app.swipeDown() }
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        attachScreen("rotor-\(direction)")
      }
      XCTAssertTrue(button("Downloads").exists)
      return
    }
    XCTFail("Could not verify the Headings rotor before swiping")
  }

  @MainActor private func checkVoiceOverDownloads() throws {
    let downloads = button("Downloads")
    downloads.tap()
    let close = button("Close")
    if !close.waitForExistence(timeout: 2), downloads.isHittable { downloads.doubleTap() }
    XCTAssertTrue(close.waitForExistence(timeout: 10))
    XCTAssertLessThan(close.frame.midY, app.frame.height * 0.4)
    XCTAssertTrue(button("Browse library").isHittable)
    for step in 0...5 {
      if step > 0 { app.swipeRight() }
      RunLoop.current.run(until: Date().addingTimeInterval(1))
      XCTAssertTrue(UIAccessibility.isVoiceOverRunning)
      attachScreen("voiceover-downloads-\(step)")
    }
  }

  @MainActor func checkSystemMotion() throws {
    let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
    // Either app may be evicted while the other one is in the foreground.
    // Resolve the current Settings screen on every visit instead of retaining a stale switch.
    func motionSwitch(startAtRoot: Bool = false) -> XCUIElement {
      if startAtRoot { settings.launch() } else { settings.activate() }
      let toggle = settings.switches["Reduce Motion"].firstMatch
      if toggle.exists { return toggle }
      let motion = settings.staticTexts["Motion"].firstMatch
      if !motion.exists {
        let access = settings.staticTexts["Accessibility"].firstMatch
        XCTAssertTrue(access.waitForExistence(timeout: 20))
        if !access.isHittable { settings.swipeUp() }
        access.tap()
      }
      XCTAssertTrue(motion.waitForExistence(timeout: 20))
      attachScreen("system-accessibility")
      motion.tap()
      XCTAssertTrue(toggle.waitForExistence(timeout: 20))
      return toggle
    }

    func setMotion(_ toggle: XCUIElement, _ state: String) {
      if toggle.value as? String == state { return }
      // When returning from the reader, Settings exposes the switch while
      // the app transition can still consume the first touch.
      XCTAssertTrue(toggle.wait(for: \.isHittable, toEqual: true, timeout: 5))
      RunLoop.current.run(until: Date().addingTimeInterval(0.8))
      for _ in 0..<2 where toggle.value as? String != state {
        tapSettingsSwitch(toggle)
        let updated = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", state), object: toggle)
        if XCTWaiter.wait(for: [updated], timeout: 3) == .completed { break }
      }
      XCTAssertEqual(toggle.value as? String, state)
    }

    var toggle = motionSwitch(startAtRoot: true)
    let original = try XCTUnwrap(toggle.value as? String)
    defer {
      toggle = motionSwitch()
      setMotion(toggle, original)
      app.activate()
    }
    for (state, name) in [("0", "motion"), ("1", "reduced")] {
      if settings.state != .runningForeground || !toggle.exists { toggle = motionSwitch() }
      setMotion(toggle, state)
      attachScreen(name + "-setting")
      if app.state == .notRunning, UIDevice.current.userInterfaceIdiom == .phone {
        try startAccessibilityCatalog()
      } else {
        app.activate()
      }
      XCTAssertTrue(button("Downloads").waitForExistence(timeout: 10))
      XCTAssertTrue(element("Continue").waitForExistence(timeout: 10))
      for index in 1...2 {
        RunLoop.current.run(until: Date().addingTimeInterval(2))
        attachScreen(name + "-\(index)")
      }
    }
  }
}
#endif
