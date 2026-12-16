#if os(macOS)
import AppKit
#endif
import ImageIO
import SwiftUI
import Testing
import UniformTypeIdentifiers
import YabaiUI
@testable import FeatureJournal

@MainActor struct JournalScreenRendersAddedTest {
  @Test func addedJournalTopAt393() async throws {
    let state = JournalScreenState(snapshot: journalScreenSnapshot(), time: JournalCurrentTimeState(timeZone: journalTestZone, clock: { jDate(10, 25) }))
    // Mount the exact production content that JournalScreen places in its ScrollView. ImageRenderer
    // cannot rasterize native scroll containers; no test-only reconstruction of its header/panels.
    try await render(JournalStatsContent(state: state).fixedSize(horizontal: false, vertical: true)
      .frame(height: 1304, alignment: .top).clipped(), name: "journal", minimumHeight: 1304)
  }
  @Test func renderJournalChartsAndSelectPeriods() async throws {
    let time = JournalCurrentTimeState(timeZone: journalTestZone, clock: { jDate(10, 25) })
    let state = JournalScreenState(snapshot: journalScreenSnapshot(), time: time)
    let selected = state.selected
    state.selectYear(true)
    try await render(JournalStatsContent(state: state).fixedSize(horizontal: false, vertical: true)
      .frame(height: 1304, alignment: .top).clipped(), name: "year-overview", minimumHeight: 1304)
    let hours = JournalBreakdown(state.hours.map { JournalValue(label: $0.hourRange, amount: $0.totalMillis) })
    let months = state.timeBreakdown()
    #expect(hours.total == months.total)
    #expect(months.rows.count == 12 && hours.rows.count == 24)
    #expect(months.rows.last?.open == nil)
    let october = try #require(months.rows[9].open)
    october()
    #expect(state.period == .MONTH && state.selected == selected)
    let days = state.pagesBreakdown()
    #expect(days.periodTitle == state.title)
    #expect(days.rows.count == 31)
    let open = try #require(days.rows[19].open)
    open()
    guard case .day(let day) = state.pages.last else { Issue.record("Missing day sheet"); return }
    #expect(day.dayOfMonth == 20)
    for (name, data) in [("hours", hours), ("monthly", months), ("daily", days)] {
      try await render(JournalBreakdownRows(data: data, choose: { _ in }), name: name, minimumHeight: 500)
    }
  }

  @Test func renderTitleBrowsersAndCheckRatings() async throws {
    var high = jSummary("Sea of Glass")
    var half = jSummary("The Long Eclipse")
    let waiting = jSummary("The Blue Hours")
    high.entry = jEntry(localBook(high.item.itemId), rating: 10, at: jDate(10, 20))
    half.entry = jEntry(localBook(half.item.itemId), rating: 9, at: jDate(10, 21))
    let overview = jOverview(finished: [waiting, half], active: [high, half])
    let reading = overview.whatYouRead(timeZone: journalTestZone)
    let cases = [("ratings", nil as Bool?, [high, half]), ("finished", false, [waiting, half]), ("unrated", true, [waiting])]
    for (name, selection, expected) in cases {
      let items = overview.browserTitles(reading: reading, waitingOnly: selection)
      #expect(items.map(\.summary) == expected)
      try await render(JournalTitleBrowser(waitingOnly: selection, titles: items, timeZone: journalTestZone,
        select: { _ in }, open: { _ in }), name: name, minimumHeight: 90)
    }
  }

  @Test func quietYearReturnsToLastReadingYear() async throws {
    let time = JournalCurrentTimeState(timeZone: journalTestZone, clock: { jDate(10, 25, year: 2027) })
    let state = JournalScreenState(snapshot: journalScreenSnapshot(), time: time)
    state.selectYear(true)
    #expect(state.overview.isEmpty)
    try await render(JournalStatsContent(state: state), name: "quiet", minimumHeight: 300)
    let target = try #require(state.emptyTarget)
    state.select(target)
    #expect(!state.overview.isEmpty)
  }

  #if os(macOS)
  @Test func journalTitleWithReviewAndHistory() async throws {
    let title = "The Long Eclipse"
    let sessions = [minuteSession(title, jDate(10, 20), 54), minuteSession(title, jDate(10, 21), 15)]
    var summary = jSummary(title, sessions: sessions)
    summary.catalogItem = localBook(title)
    for name in ["history", "review"] {
      if name == "review" { summary.entry = jEntry(localBook(title), rating: 9, at: jDate(10, 21)) }
      // ImageRenderer cannot render the native multiline field. Host the actual editor.
      let frame = CGRect(x: 0, y: 0, width: 393, height: 852)
      let content = JournalItemPage(summary: summary, onSave: { _, _, _ in }, onOpen: { _ in }, onRemove: {})
        .frame(width: frame.width, height: frame.height, alignment: .top)
        .background(DesignTokens.graphite.colors.background.color).appTheme(DesignTokens.graphite)
        .environment(\._accessibilityReduceMotion, true)
      let host = NSHostingView(rootView: content)
      let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
      window.contentView = host
      window.orderFront(nil)
      defer { window.orderOut(nil); window.contentView = nil }
      host.layoutSubtreeIfNeeded()
      try await Task.sleep(for: .milliseconds(100))
      host.layoutSubtreeIfNeeded()
      let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
      host.cacheDisplay(in: host.bounds, to: image)
      let data = try #require(image.representation(using: .png, properties: [:]))
      #expect(image.pixelsWide >= 393 && image.pixelsHigh >= 852)
      let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/slice58-renders")
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      try data.write(to: directory.appendingPathComponent(name + ".png"))
    }
  }
  #endif

  @Test func renderSingleDayTiming() async throws {
    let title = "The Long Eclipse"
    let session = jSession(item: localBook(title), start: jDate(10, 20, 1), end: jDate(10, 20, 2, 49), from: 1, to: 82)
    let summary = jSummary(title, sessions: [session])
    let overview = jOverview(active: [summary])
    try await render(JournalDaySheetContent(day: jDay(20), overview: overview,
      timeZone: journalTestZone, onOpenItem: { _ in }), name: "day-single", minimumHeight: 180)
  }

  @Test func addedDaySheetRender() async throws {
    let overview = computePeriodOverview(snapshot: journalScreenSnapshot(), period: .MONTH, referenceEpochMillis: jDate(10, 20), timeZone: journalTestZone)
    let day = try #require(overview.activityDays.first { $0.dayOfMonth == 20 })
    try await render(VStack(spacing: 0) {
      AppPanelHeader(nil, onClose: {})
      JournalDaySheetContent(day: day, overview: overview, timeZone: journalTestZone, onOpenItem: { _ in })
    }, name: "day", minimumHeight: 700)
  }
  @Test(arguments: [false, true]) func addedFinishedSheetRender(hasNext: Bool) async throws {
    let book = testBook.copy { $0.title = "The Long Eclipse" }
    let state = JournalFinishedState(next: hasNext ? .init(item: book, title: "A Light Beyond", label: "Up next in The Long Eclipse") : nil, onSave: { _, _ in }, onClose: { _ in })
    try await state.appear(reduceMotion: true)
    try await state.rating.appear(animate: true, reduceMotion: true)
    let colors = appCoverColors(.init(ambient: Int32(bitPattern: 0xff443322), ambientSecond: Int32(bitPattern: 0xff665544), accent: nil), dark: true, fallbackAccent: DesignTokens.graphite.colors.primary, fallbackOnAccent: DesignTokens.graphite.colors.onPrimary)
    // The production screen is mounted below the actual kit header, without a native modal or
    // ScrollView between it and ImageRenderer. Its injected sleep settles the entrance immediately.
    try await render(VStack(spacing: 0) {
      AppPanelHeader("Finished", onClose: {})
      JournalFinishedScreen(item: book, title: "The Long Eclipse", subtitle: "Mira Kalden", colors: colors, state: state, sleep: { _ in })
    }, name: hasNext ? "finished-next" : "finished-alone",
       minimumHeight: hasNext ? 500 : 365, maximumHeight: hasNext ? nil : 460)
    #expect(state.rating.appearedStars == MaxStars)
  }
  @Test func addedYearAndEmptyRenders() async throws {
    let state = JournalScreenState(snapshot: journalScreenSnapshot(), time: JournalCurrentTimeState(timeZone: journalTestZone, clock: { jDate(10, 25) }))
    state.selectYear(true)
    try await render(JournalReadingDaysPanel(state: state).padding(AppLayout.gutter), name: "year", minimumHeight: 400)
    let empty = JournalScreenState(snapshot: JournalSnapshot(), time: state.time)
    // First visit has no period picker. Verify the app callback adds a full action row.
    #expect(empty.snapshot.firstJournalAtEpochMillis() == nil)
    let compact = try await render(JournalStatsContent(state: empty), name: "empty-no-action", minimumHeight: 160)
    let withAction = try await render(JournalStatsContent(state: empty, onOpenLibrary: {}),
                                      name: "empty", minimumHeight: compact + Int(AppLayout.buttonHeight))
    #expect(withAction > compact)
  }
  @Test func addedReadingAndShelfRenders() async throws {
    let state = JournalScreenState(snapshot: journalScreenSnapshot(), time: JournalCurrentTimeState(timeZone: journalTestZone, clock: { jDate(10, 25) }))
    state.toggleAll(); state.toggleOpened()
    try await render(JournalWhatYouReadPanel(state: state, open: { _ in }).padding(AppLayout.gutter), name: "reading-expanded", minimumHeight: 700)
    var rated = jSummary("The Long Eclipse")
    rated.item = rated.item.copy { $0.itemSecondaryText = "Mira Kalden" }
    rated.entry = jEntry(rating: 9, at: jDate(10, 20))
    // The exact production row, mounted outside its native ScrollView, at the beginning and
    // end of its viewport. The latter includes the terminal 'more' tile after twelve covers.
    let shelf = [rated] + (1...12).map { jSummary("Book \($0)") }
    let content = JournalCoverShelfRow(items: shelf, onOpen: { _ in }, onSeeAll: {})
    try await render(content.fixedSize().frame(width: 361, alignment: .leading).clipped().padding(AppLayout.gutter), name: "shelf-start", minimumHeight: 160)
    try await render(content.fixedSize().frame(width: 361, alignment: .trailing).clipped().padding(AppLayout.gutter), name: "shelf-end", minimumHeight: 160)
    try await render(AppJournalReadPlaceholders().padding(AppLayout.inset), name: "loading", minimumHeight: 300, minimumColors: 5)
  }
  @discardableResult
  private func render<V: View>(_ view: V, name: String, minimumHeight: Int, maximumHeight: Int? = nil, minimumColors: Int = 20) async throws -> Int {
    let content = view.frame(width: 393).fixedSize(horizontal: false, vertical: true)
      .transaction { $0.animation = nil; $0.disablesAnimations = true }
      .background(DesignTokens.graphite.colors.background.color).appTheme(DesignTokens.graphite)
    let renderer = ImageRenderer(content: content)
    renderer.scale = 1
    // Rendering mounts the real views and starts their .task effects. The injected entrance
    // sleep completes immediately; yield so those effects finish, then capture the settled view.
    _ = renderer.cgImage
    for _ in 0..<4 { await Task.yield() }
    let image = try #require(renderer.cgImage)
    #expect(image.width == 393); #expect(image.height >= minimumHeight)
    // A standalone completion has a compact jacket row, without space for a next book.
    if let maximumHeight { #expect(image.height <= maximumHeight) }
    let pixels = try #require(image.dataProvider?.data)
    // A nonnil image of only the background is not a render smoke pass.
    let bytes = CFDataGetBytePtr(pixels)!
    let count = CFDataGetLength(pixels)
    #expect(Set(stride(from: 0, to: count, by: 4).map { bytes[$0] }).count > minimumColors, "Nonblank production render: \(name)")
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/slice58-renders")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let destination = try #require(CGImageDestinationCreateWithURL(root.appendingPathComponent(name + ".png") as CFURL, UTType.png.identifier as CFString, 1, nil))
    CGImageDestinationAddImage(destination, image, nil)
    #expect(CGImageDestinationFinalize(destination))
    return image.height
  }
}
