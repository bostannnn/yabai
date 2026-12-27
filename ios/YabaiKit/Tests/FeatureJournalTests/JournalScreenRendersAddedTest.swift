#if os(macOS)
import AppKit
#endif
import CoreModel
import ImageIO
import SwiftUI
import Testing
import UniformTypeIdentifiers
import YabaiUI
@testable import FeatureJournal

@MainActor struct JournalScreenRendersAddedTest {
  @Test func periodScalesOnOneLineBesideBothArrows() async throws {
    let width = 375 - 2 * AppLayout.gutter
    func periodWidth(_ month: Int, _ type: DynamicTypeSize) async throws -> CGFloat {
      let time = JournalCurrentTimeState(timeZone: journalTestZone, clock: { jDate(month, 1) })
      let state = JournalScreenState(snapshot: .init(sessions: []), time: time)
      let probe = JournalTextProbe()
      let header = JournalHeader(state: state, wide: false).dynamicTypeSize(type)
        .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
          GeometryReader { proxy in
            let _ = probe.record(layouts, in: proxy)
            Color.clear
          }
        }
      try await render(header, name: "header-\(month)-\(type)", minimumHeight: 1, width: width)
      #expect(probe.lineStarts[state.title.utf16.count] == [0])
      let title = try #require(probe.frames.min { $0.minY < $1.minY })
      #expect(title.maxX <= width - 2 * (AppLayout.iconButtonSize + AppLayout.headingGap) + 1)
      return title.width
    }
    let normal = try await periodWidth(5, .large)
    let largest = try await periodWidth(5, .accessibility5)
    #expect(largest > normal)
    _ = try await periodWidth(9, .accessibility5)
  }

  @Test func addedJournalTopAt393() async throws {
    let state = JournalScreenState(snapshot: journalScreenSnapshot(), time: JournalCurrentTimeState(timeZone: journalTestZone, clock: { jDate(10, 25) }))
    // Mount the exact production content that JournalScreen places in its ScrollView. ImageRenderer
    // cannot rasterize native scroll containers; no test-only reconstruction of its header/panels.
    try await render(JournalStatsContent(state: state), name: "journal", minimumHeight: 1304)
  }
  @Test func renderJournalChartsAndSelectPeriods() async throws {
    let time = JournalCurrentTimeState(timeZone: journalTestZone, clock: { jDate(10, 25) })
    let state = JournalScreenState(snapshot: journalScreenSnapshot(), time: time)
    let selected = state.selected
    state.selectYear(true)
    try await render(JournalStatsContent(state: state), name: "year-overview", minimumHeight: 1304)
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
      // Each fixture contains exactly one positive bucket. The sheet keeps all slots in
      // the plot, but a second list row (including an empty bucket) must not be visible.
      #expect(data.listed.count == 1)
      // Reserve both grid gaps around the chart, in addition to the one visible row.
      let header = (data.periodTitle == nil ? 112 : 140) + 2 * Int(AppLayout.gridGap)
      try await render(JournalBreakdownRows(data: data, choose: { _ in }), name: name,
                       minimumHeight: header + 40, maximumHeight: header + 80)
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
    for (name, theme) in [("history", DesignTokens.graphite), ("review", DesignTokens.graphite),
                          ("review-paper", DesignTokens.paper), ("review-oled", DesignTokens.oled),
                          ("review-contrast", DesignTokens.highContrast)] {
      if name != "history" { summary.entry = jEntry(localBook(title), rating: 9, at: jDate(10, 21)) }
      // ImageRenderer cannot render the native multiline field. Host the actual editor.
      let frame = CGRect(x: 0, y: 0, width: 393, height: 852)
      let content = JournalItemPage(summary: summary, onSave: { _, _, _ in }, onOpen: { _ in }, onRemove: {})
        .frame(width: frame.width, height: frame.height, alignment: .top)
        .background { LoopPanelFill() }.appTheme(theme)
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
        .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/journal/fix")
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
       // The field's label stands above its box, so the sheet is 466 pt.
       minimumHeight: hasNext ? 500 : 365, maximumHeight: hasNext ? nil : 470)
    #expect(state.rating.appearedStars == MaxStars)
  }
  @Test func addedYearAndEmptyRenders() async throws {
    let state = JournalScreenState(snapshot: journalScreenSnapshot(), time: JournalCurrentTimeState(timeZone: journalTestZone, clock: { jDate(10, 25) }))
    state.selectYear(true)
    try await render(JournalReadingDaysPanel(state: state).padding(AppLayout.gutter), name: "year-calendar", minimumHeight: 400)
    let empty = JournalScreenState(snapshot: JournalSnapshot(), time: state.time)
    // First visit has no period picker. Verify the app callback adds a full action row.
    #expect(empty.snapshot.firstJournalAtEpochMillis() == nil)
    let compact = try await render(JournalStatsContent(state: empty), name: "empty-no-action", minimumHeight: 140)
    let withAction = try await render(JournalStatsContent(state: empty, onOpenLibrary: {}),
                                      name: "empty", minimumHeight: compact + Int(AppLayout.buttonHeight))
    #expect(withAction > compact)
  }
  @Test func addedReadingAndShelfRenders() async throws {
    let state = JournalScreenState(snapshot: journalScreenSnapshot(), time: JournalCurrentTimeState(timeZone: journalTestZone, clock: { jDate(10, 25) }))
    try await render(JournalWhatYouReadPanel(state: state).padding(AppLayout.gutter), name: "reading", minimumHeight: 280)
    var rated = jSummary("The Long Eclipse")
    rated.item = rated.item.copy { $0.itemSecondaryText = "Mira Kalden" }
    rated.entry = jEntry(rating: 9, at: jDate(10, 20))
    let shelf = [rated] + (1...12).map { jSummary("Book \($0)") }
    let overview = jOverview(finished: shelf)
    let titles = overview.browserTitles(reading: overview.whatYouRead(timeZone: journalTestZone), waitingOnly: false)
    let content = JournalCoverRow(items: titles, timeZone: journalTestZone, longest: nil, open: { _ in })
    for (name, alignment) in [("shelf-start", Alignment.leading), ("shelf-end", Alignment.trailing)] {
      try await render(AppJournalPanel(.finished) { _ in
        content.fixedSize().frame(width: 321, alignment: alignment).clipped()
      }.padding(AppLayout.gutter), name: name, minimumHeight: 250)
    }
    let loading = JournalScreenState(snapshot: .init(sessions: state.snapshot.sessions), time: state.time)
    #expect(loading.snapshot.booksLoading)
    try await render(JournalWhatYouReadPanel(state: loading).padding(AppLayout.gutter), name: "loading", minimumHeight: 260)
    let single = jOverview(finished: [rated])
    let model = try #require(single.ratings(reading: single.whatYouRead()))
    try await render(JournalRatingsPanel(state: state, model: model).padding(AppLayout.gutter), name: "one-rating", minimumHeight: 200)
  }

  @Test func paperAndHighContrastAndAccessibility() async throws {
    let now = jDate(10, 25)
    let books = ["Sea", "Glass", "Blue", "Sky", "Snow", "Silk", "Ash", "Dusk", "Rain", "Air", "Wind", "Oak", "Dawn", "Moon"]
      .map { name in localBook(name).copy { $0.bookMetadata = BookMetadata(authors: ["Lee"], genres: ["Poetry"]) } }
    let end = jDate(10, 20, 12)
    let events = books.map { jEvent($0.id, item: $0, type: .FINISHED, fromPage: 1, page: 80, at: end) }
    let sessions = books.enumerated().map { index, book in
      jSession(book.id, item: book, start: jDate(10, index + 1, 8), end: jDate(10, index + 1, 9, 15), from: 1, to: 80)
    }
    let entries = books.prefix(13).enumerated().map { jEntry($1, rating: $0 == 0 ? 6 : 9, at: end) }
    let snapshot = JournalStateComputer(nowEpochMillis: { now }).snapshot(events: events, sessions: sessions,
      entries: entries, catalogItemsById: ModelStringMap(books.map { ($0.id, $0) }), timeZone: journalTestZone)
    let state = JournalScreenState(snapshot: snapshot, time: JournalCurrentTimeState(timeZone: journalTestZone, clock: { now }))
    let ratings = try #require(state.ratings)
    #expect(ratings.halves.max() == 12)
    let histogram = JournalRatingsPanel(state: state, model: ratings).padding(AppLayout.gutter)
    try await render(histogram.appTheme(DesignTokens.highContrast), name: "contrast-ratings", minimumHeight: 220, width: 375)
    var tileHeights: [Int] = []
    for (name, theme, type) in [("month", DesignTokens.graphite, DynamicTypeSize.large),
                                ("year", DesignTokens.paper, .large),
                                ("contrast", DesignTokens.highContrast, .large),
                                ("month-ax2", DesignTokens.graphite, .accessibility2),
                                ("month-ax5", DesignTokens.graphite, .accessibility5)] {
      state.selectYear(name == "year")
      let page = JournalStatsContent(state: state).background(theme.colors.background.color).appTheme(theme)
        .dynamicTypeSize(type)
      #if os(macOS)
      try await capturePage(page, name: name)
      #else
      try await render(page, name: name, minimumHeight: 1600, width: 375)
      #endif
      if type.isAccessibilitySize {
        let width = AppJournalMetrics.coverWidth(for: type)
        let viewport = 375 - 2 * AppLayout.gutter - AppLayout.inset
        #expect(width + AppLayout.gridGap < viewport)
        let title = "Letters to a Lighthouse"
        let row = JournalReadItem(summary: jSummary(title), readingMillis: 445_140_000,
                                  readingDays: 23, pages: 0, finishedAtEpochMillis: nil)
        #expect(row.amount == "123 h 39 min")
        let tile = JournalCoverRow(items: [row], timeZone: journalTestZone, longest: row.readingMillis, open: { _ in })
        tileHeights.append(try await measure(tile, type: type, name: name + "-tile", width: width,
                                            minimumTexts: 3, title: title))
        let finishedTitle = "Channel Markers"
        let finished = JournalReadItem(summary: jSummary(finishedTitle), readingMillis: 0,
                                       readingDays: 1, pages: 0, finishedAtEpochMillis: 1)
        let finishedTile = JournalCoverRow(items: [finished], timeZone: journalTestZone, longest: nil, open: { _ in })
        try await measure(finishedTile, type: type, name: name + "-finished", width: width,
                          minimumTexts: 3, title: finishedTitle)
        try await measure(JournalReadingDaysPanel(state: state).padding(AppLayout.gutter),
                          type: type, name: name + "-days", width: 375, minimumTexts: 38)
        try await measure(JournalCurvePanel(state: state, pages: true).padding(AppLayout.gutter),
                          type: type, name: name + "-pages", width: 375, minimumTexts: 8)
        try await measure(JournalMostReadPanel(state: state).padding(AppLayout.gutter),
                          type: type, name: name + "-names", width: 375, minimumTexts: 8)
        try await measure(histogram, type: type, name: name + "-ratings", width: 375, minimumTexts: 16)
        try await measure(JournalAurora(hours: state.hours, pace: state.summary.paceLine()).padding(AppLayout.gutter),
                          type: type, name: name + "-hours", width: 375, minimumTexts: 9)
      }
    }
    try #require(tileHeights.count == 2)
    #expect(tileHeights[1] > tileHeights[0])
  }

  // ImageRenderer omits native horizontal scroll content. Host the whole page at its ideal height.
  #if os(macOS)
  private func capturePage<V: View>(_ page: V, name: String) async throws {
    let host = NSHostingView(rootView: page.frame(width: 375).fixedSize(horizontal: false, vertical: true)
      .environment(\._accessibilityReduceMotion, true))
    let size = host.fittingSize
    #expect(size.width == 375 && size.height > 1600)
    let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    window.orderFront(nil)
    defer { window.orderOut(nil); window.contentView = nil }
    try await Task.sleep(for: .milliseconds(150))
    host.setFrameSize(host.fittingSize)
    host.layoutSubtreeIfNeeded()
    #expect(host.bounds.height >= host.fittingSize.height)
    let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: image)
    let data = try #require(image.representation(using: .png, properties: [:]))
    let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/journal/fix")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try data.write(to: directory.appendingPathComponent(name + ".png"))
  }
  #endif

  @discardableResult
  private func measure<V: View>(_ panel: V, type: DynamicTypeSize, name: String,
                                width: CGFloat, minimumTexts: Int, title: String? = nil) async throws -> Int {
    let probe = JournalTextProbe()
    let content = panel.dynamicTypeSize(type).overlayPreferenceValue(Text.LayoutKey.self) { layouts in
      GeometryReader { proxy in
        let _ = probe.record(layouts, in: proxy)
        Color.clear
      }
    }
    let height = try await render(content, name: name, minimumHeight: 1, width: width)
    if let title {
      // The title is the only text of this length in each single-book fixture.
      let starts = try #require(probe.lineStarts[title.utf16.count])
      for offset in starts.dropFirst() {
        #expect(title.prefix(offset).last == " ", "\(name) split ‘\(title)’ at \(offset)")
      }
    }
    #expect(probe.frames.count >= minimumTexts, "\(name) measured \(probe.frames.count) texts")
    #expect(!probe.truncated, "\(name) truncated text")
    let bounds = CGRect(x: 0, y: 0, width: width, height: CGFloat(height)).insetBy(dx: -1, dy: -1)
    for (index, frame) in probe.frames.enumerated() {
      #expect(bounds.contains(frame), "\(name) outside \(bounds): \(frame)")
      for other in probe.frames.prefix(index) {
        #expect(!frame.insetBy(dx: 1, dy: 1).intersects(other), "\(name) overlap: \(frame) and \(other)")
      }
    }
    return height
  }

  @discardableResult
  private func render<V: View>(_ view: V, name: String, minimumHeight: Int, maximumHeight: Int? = nil, minimumColors: Int = 20, width: CGFloat = 393) async throws -> Int {
    let content = view.frame(width: width).fixedSize(horizontal: false, vertical: true)
      .transaction { $0.animation = nil; $0.disablesAnimations = true }
      .background(DesignTokens.graphite.colors.background.color).appTheme(DesignTokens.graphite)
    let renderer = ImageRenderer(content: content)
    renderer.scale = 1
    // Rendering mounts the real views and starts their .task effects. The injected entrance
    // sleep completes immediately; yield so those effects finish, then capture the settled view.
    _ = renderer.cgImage
    for _ in 0..<4 { await Task.yield() }
    let image = try #require(renderer.cgImage)
    #expect(image.width == Int(width))
    #expect(image.height >= minimumHeight, "\(name) was \(image.height) pt high")
    // A standalone completion has a compact jacket row, without space for a next book.
    if let maximumHeight { #expect(image.height <= maximumHeight) }
    let pixels = try #require(image.dataProvider?.data)
    // A nonnil image of only the background is not a render smoke pass.
    let bytes = CFDataGetBytePtr(pixels)!
    let count = CFDataGetLength(pixels)
    #expect(Set(stride(from: 0, to: count, by: 4).map { bytes[$0] }).count > minimumColors, "Nonblank production render: \(name)")
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/journal/fix")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let destination = try #require(CGImageDestinationCreateWithURL(root.appendingPathComponent(name + ".png") as CFURL, UTType.png.identifier as CFString, 1, nil))
    CGImageDestinationAddImage(destination, image, nil)
    #expect(CGImageDestinationFinalize(destination))
    return image.height
  }
}

@MainActor private final class JournalTextProbe {
  var frames: [CGRect] = []
  var truncated = false
  var lineStarts: [Int: [Int]] = [:]

  func record(_ layouts: Text.LayoutKey.Value, in proxy: GeometryProxy) {
    truncated = layouts.contains { $0.layout.isTruncated }
    lineStarts.removeAll()
    frames = layouts.compactMap { text in
      let lines = text.layout.map { line in line.flatMap { $0.characterIndices } }
      if let first = lines.first?.first, let last = lines.last?.last {
        lineStarts[first.distance(to: last) + 1] = lines.compactMap { $0.first }.map { first.distance(to: $0) }
      }
      let origin = proxy[text.origin]
      let rect = text.layout.reduce(CGRect.null) { $0.union($1.typographicBounds.rect) }
      return rect.isEmpty ? nil : rect.offsetBy(dx: origin.x, dy: origin.y)
    }
  }
}
