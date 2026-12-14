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
    try await render(AppCoverAccentTheme(colors: colors) {
      VStack(spacing: 0) {
        AppPanelHeader(nil, onClose: {}, contentColor: colors.content.color)
        JournalFinishedScreen(item: book, title: "The Long Eclipse", subtitle: "Mira Kalden", colors: colors, state: state, sleep: { _ in })
      }.background(colors.tintStart.color)
    }, name: hasNext ? "finished-next" : "finished-alone", minimumHeight: 500)
    #expect(state.rating.appearedStars == MaxStars)
  }
  @Test func addedYearAndEmptyRenders() async throws {
    let state = JournalScreenState(snapshot: journalScreenSnapshot(), time: JournalCurrentTimeState(timeZone: journalTestZone, clock: { jDate(10, 25) }))
    state.selectYear(true)
    try await render(JournalReadingDaysPanel(state: state).padding(AppLayout.gutter), name: "year", minimumHeight: 400)
    let empty = JournalScreenState(snapshot: JournalSnapshot(), time: state.time)
    try await render(JournalStatsContent(state: empty), name: "empty", minimumHeight: 300)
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
  private func render<V: View>(_ view: V, name: String, minimumHeight: Int, minimumColors: Int = 20) async throws {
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
  }
}
