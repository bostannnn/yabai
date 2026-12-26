import CoreModel
import Observation
import SwiftUI
import Synchronization
import Testing
import YabaiUI

@testable import FeatureLibrary

#if os(macOS)
@MainActor struct LibraryScreenTopContentTest {
  @Test func readyEmptyTopContentContractDoesNotLeaveDelayedGridShift() async throws {
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "top-content-ready-empty")
    input.hasTopContent = true
    input.isLoadingSource = true
    let state = LibraryScreenState(input: input)
    let geometry = ScreenTestTopGeometry()
    var slots = LibraryScreenSlots()
    slots.topContent = { _ in
      AnyView(Color.clear.frame(height: 120).accessibilityElement(children: .ignore)
        .accessibilityLabel("Top content").accessibilityIdentifier("fix-top-slot")
        .onAppear { geometry.slotVisible = true }
        .onDisappear { geometry.slotVisible = false })
    }
    slots.headingActions = { _ in
      AnyView(Color.clear.frame(width: 1, height: 1)
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: {
          geometry.headingBottom = $0
        })
    }
    let mount = ScreenTestMount(LibraryScreen(state: state, slots: slots))
    defer { mount.close() }
    try await mount.settle { geometry.slotVisible && geometry.headingBottom != nil }
    #expect(state.leadingCount == 2)
    // Commit at the next clock frame while the same graph and its effects remain mounted.
    let clock = ContinuousClock()
    try await clock.sleep(for: .milliseconds(16))
    input.hasTopContent = false
    input.isLoadingSource = false
    input.items = [screenItem()]
    state.update(input)
    let oldHeadingBottom = geometry.headingBottom
    try await mount.settle { !geometry.slotVisible && geometry.headingBottom != oldHeadingBottom }
    #expect(state.leadingCount == 1)
    let before = try #require(geometry.headingBottom)
    let pixels = try mount.pixels()
    try await clock.sleep(for: .seconds(1))
    mount.host.layoutSubtreeIfNeeded()
    #expect(!geometry.slotVisible)
    #expect(!state.input.hasTopContent)
    #expect(geometry.headingBottom == before)
    #expect(screenPixelDifference(pixels, try mount.pixels()) <= 1)
  }
  @Test(.disabled("Requires iPhone UI automation to compare the first lazy-grid card's native bounds across the held animation clock; the mounted Mac test checks the actual slot and heading/grid boundary."))
  func readyEmptyTopContentContractDoesNotLeaveDelayedGridShift_device() {}
}
@MainActor private final class ScreenTestTopGeometry {
  var slotVisible = false
  var headingBottom: CGFloat?
}
#endif
@MainActor struct LibraryCoverActionCardMarqueeTest {
  @Test func long_title_marquee_settles_after_its_pass() async throws {
    let title = "An Extraordinarily Long Comic Title For Marquee Testing"
    let state = LibraryCardMarqueeState(title: title, textWidth: 450, availableWidth: 160)
    let clock = ScreenTestClock()
    func pixels() throws -> Data {
      try screenPixels(
        Text(title).offset(x: state.offset(elapsed: Double(clock.now) / 1000))
          .frame(width: 160).clipped())
    }
    try await clock.sleep(3_000)
    let moving = try pixels()
    try await clock.sleep(500)
    #expect(try screenPixelDifference(moving, pixels()) > 1)
    try await clock.sleep(60_000)
    let settled = try pixels()
    for _ in 0..<6 {
      try await clock.sleep(500)
      #expect(try screenPixelDifference(settled, pixels()) <= 1)
    }
    #expect(state.offset(elapsed: Double(clock.now) / 1000) == 0)
    #expect(state.duration < 60)
  }

  @Test func onePassUsesUTF16LengthDelaySpeedAndSlotGap() {
    let title = String(repeating: "a", count: 30) + "📖"
    let pass = LibraryCardMarqueeState(title: title, textWidth: 240, availableWidth: 90)
    #expect(pass.offset(elapsed: 0) == 0)
    #expect(pass.offset(elapsed: 1.2) == 0)
    #expect(abs(pass.offset(elapsed: 2.2) + 30) < 0.001)
    #expect(abs(pass.offset(elapsed: 10.1) + 267) < 0.001)
    #expect(pass.offset(elapsed: 10.2) == 0)
    #expect(pass.offset(elapsed: 15) == 0)
    for (text, width) in [(String(repeating: "a", count: 31), 240), (title, 90), (title, 89)] {
      let idle = LibraryCardMarqueeState(title: text, textWidth: CGFloat(width), availableWidth: 90)
      #expect(idle.duration == 0)
      #expect(idle.offset(elapsed: 2) == 0)
    }
  }

  @Test func titleMeasurementReusedUntilTitleStyleOrWidthChanges() {
    let cache = LibraryTitleWidthCache()
    var calls = 0
    func width(_ title: String, _ comic: Bool, _ slot: CGFloat, larger: Bool = false) -> CGFloat {
      let base = larger ? LoopReadingLayout.largerGridTitle : DesignTokens.Typography.labelMedium
      let style = AppBookType.title(base, comic: comic)
      return cache.width(for: .init(title: textKey(title), style: style, width: slot)) {
        calls += 1
        return CGFloat(calls)
      }
    }
    #expect(width("é", true, 120) == 1)
    #expect(width("é", true, 120) == 1)
    #expect(width("e\u{301}", true, 120) == 2)
    // Switching between a book and a comic now preserves the face and its measurement.
    #expect(width("e\u{301}", false, 120) == 2)
    #expect(width("e\u{301}", false, 120, larger: true) == 3)
    #expect(width("e\u{301}", false, 130, larger: true) == 4)
    #expect(width("e\u{301}", false, 130, larger: true) == 4)
    #expect(calls == 4)
  }
}
@MainActor struct LibraryScreenGridActionsTest {
  @Test func accessibleGridReflowsWithoutChangingTheUsersDensity() throws {
    func columns(_ size: LibraryCoverSize, largeText: Bool) throws -> Int {
      try libraryGridColumns(availableWidth: 370, metrics: .init(cellSizeDp: size.layoutCellSize(largeText: largeText)),
                             pixelsPerPoint: 3).count
    }
    #expect(try columns(.Small, largeText: true) == 2)
    #expect(try columns(.Small, largeText: false) == 3)
    #expect(try columns(.Tiny, largeText: true) == 4)
    #expect(try columns(.Huge, largeText: true) == 1)
  }

  @Test func smallGridKeepsTheProgressTrackAndFullSpokenValue() {
    func card(_ label: String, issues: Int? = nil) -> LibraryCoverActionCard {
      let book = screenItem(title: "Night Ferry", issues: issues)
      return LibraryCoverActionCard(item: book, title: book.title, coverImageUrlProvider: { _, _ in nil },
        trailingText: label, gridSize: .Small, progress: 0.42, onClick: {})
    }
    #expect(!card("42%").showsTrailingLabel)
    #expect(card("42%").spokenDetails == "42%")
    #expect(card("212 pages").showsTrailingLabel)
    #expect(card("12 issues · 42%", issues: 12).showsTrailingLabel)
  }

  @Test func densityControlsGridCaptionsAndPreservesBookActions() throws {
    let title = "Три товарища в городе, где никогда не заканчивается лето"
    let book = ReadableItem(id: "book", sourceType: .KAVITA, libraryId: "library",
      title: title, format: .EPUB, bookMetadata: .init(author: "Мира Калден"))
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "density", items: [book])
    input.actionContext = .init(progressByItemId: [book.id: .init(label: "42%", fraction: 0.42)])
    for size in LibraryCoverSize.allCases {
      input.gridCellSizeDp = size.cellSizeDp
      let card = LibraryGridCoverCard(item: book, state: LibraryScreenState(input: input))
      #expect(card.model.size == size)
      #expect(card.model.showTitle == (size != .Tiny))
      #expect(card.metaLabel == "42%")
      #expect(card.model.menu.first?.action == .bookPage)
      #expect(size.byline(for: book, title: title) == (size == .Large || size == .Huge ? "Мира Калден" : nil))
      let columns = try libraryGridColumns(availableWidth: 370, metrics: .init(cellSizeDp: size.cellSizeDp), pixelsPerPoint: 3)
      let width = CGFloat(columns.cellWidth)
      func render(_ type: DynamicTypeSize) throws -> CGImage {
        let view = card.frame(width: width).dynamicTypeSize(type).appTheme(DesignTokens.graphite)
        return try #require(ImageRenderer(content: view).cgImage)
      }
      let standard = try render(.large)
      let larger = try render(.accessibility3)
      #expect(abs(CGFloat(standard.width) - width) <= 1)
      #expect(larger.width == standard.width)
      if size.showsTitle { #expect(larger.height > standard.height) }
      else { #expect(larger.height == standard.height) }
    }
  }

  @Test func gridMoreActionsOpensTheBookPage() {
    let item = screenItem()
    let opened = Mutex<ReadableItem?>(nil)
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "grid-actions", items: [item])
    input.actionContext = .init(
      progressByItemId: [item.id: .init(label: "42%", fraction: 0.42)],
      downloadableItemIds: [item.id], onOpenItemPage: { item in opened.withLock { $0 = item } })
    let state = LibraryScreenState(input: input)
    let card = LibraryGridCoverCard(item: item, state: state)
    #expect(card.title == "Akira 1")
    #expect(card.metaLabel == "42%")
    // iPhone: long-press menu's Book page replaces the under-cover More actions button.
    #expect(state.menuEntries(for: item).first?.action == .bookPage)
    state.perform(.bookPage, item: item)
    #expect(opened.withLock { $0 } == item)
  }
  @Test func gridModeShowsSeriesIssueCountUnderTheTitle() {
    let item = screenItem("series", title: "Akira", issues: 12)
    var input = LibraryScreenInput(
      source: .KAVITA, browseContextKey: "grid-issue-count", items: [item])
    input.sortMode = .ISSUE_COUNT
    let card = LibraryGridCoverCard(item: item, state: .init(input: input))
    #expect(card.title == "Akira")
    #expect(card.metaLabel == "12 issues")
  }
  @Test func alphabetNavigationHiddenDuringSearch() {
    var input = LibraryScreenInput(
      source: .KAVITA, browseContextKey: "search",
      items: [screenItem("b", title: "Batman"), screenItem("c", title: "Catwoman")])
    input.sortMode = .TITLE
    input.searchQuery = "bat"
    #expect(!LibraryScreenState(input: input).railVisible)
  }
  @Test func alphabetNavigationShownWhenSearchIsBlank() {
    var input = LibraryScreenInput(
      source: .KAVITA, browseContextKey: "search",
      items: [screenItem("b", title: "Batman"), screenItem("c", title: "Catwoman")])
    input.sortMode = .TITLE
    let state = LibraryScreenState(input: input)
    #expect(state.railVisible)
    #expect(state.letters == ["B", "C"])
  }
}
#if os(macOS)
private let skeletonPulseDriftTolerance = 16

@MainActor struct LibraryLoadingStateTest {
  @Test func grid_library_loading_state_uses_grid_skeleton() async throws {
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "kavita:root")
    input.isLoadingSource = true
    let state = LibraryScreenState(input: input)
    let mount = ScreenTestMount(LibraryScreen(state: state))
    defer { mount.close() }
    #expect(state.loading && state.itemCount == 0)
    #expect(LibraryGridLoadingTag == "library-grid-loading")
    let screen = LibraryScreen(state: state)
    // One render transaction gives the screen and reference the same skeleton pulse clock.
    let pair = try #require(ImageRenderer(content: HStack(alignment: .top, spacing: 0) {
      screen.emptyGridContent(columns: 3).frame(width: 361)
      LoadingLibraryState(columns: 3).frame(width: 361)
    }).cgImage)
    let loadingImage = try #require(pair.cropping(to: CGRect(x: 0, y: 0, width: 361, height: pair.height)))
    let referenceImage = try #require(pair.cropping(to: CGRect(x: 361, y: 0, width: 361, height: pair.height)))
    // Each skeleton card runs its own `TimelineView(.animation)` pulse, so under load the cards of one render sample
    // clock times a few milliseconds apart (about 0.3 per channel per millisecond at the steepest). The tolerance
    // allows about 50 ms of drift; a different branch differs by far more (checked below).
    #expect(screenPixelDifference(try screenImagePixels(loadingImage), try screenImagePixels(referenceImage))
      <= skeletonPulseDriftTolerance)
    let loading = try screenPixels(screen.emptyGridContent(columns: 3).frame(width: 361))
    input.isLoadingSource = false
    state.update(input)
    #expect(screenPixelDifference(loading,
      try screenPixels(screen.emptyGridContent(columns: 3).frame(width: 361))) > skeletonPulseDriftTolerance)
  }
  @Test(.disabled("Requires iPhone UI automation for the skeleton tag inside the native lazy grid; macOS hides skeleton children from accessibility. The active test renders the screen's state-driven branch."))
  func grid_library_loading_state_uses_grid_skeleton_device() {}
}
@MainActor struct LibraryCoverPrefetchSmokeTest {
  @Test func changed_prefetch_key_is_fetched_again_on_the_next_visible_pass() async throws {
    let first = screenItem("series-1")
    let second = screenItem("series-2")
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "kavita", items: [first])
    let state = LibraryScreenState(input: input)
    let version = Mutex(1)
    var signaled: [String] = []
    state.coverURL = { _, _ in nil }
    state.prefetchKey = { "\($0.id):coverv=\(version.withLock { $0 }):\($1)" }
    state.onCoverVisible = { item, _ in signaled.append(item.id) }
    let mount = ScreenTestMount(LibraryScreen(state: state))
    defer { mount.close() }
    try await mount.settle { signaled.count == 1 }
    #expect(signaled == [first.id])
    version.withLock { $0 = 2 }
    input.items = [first, second]
    state.update(input)
    try await mount.settle { signaled.count == 3 }
    #expect(signaled == [first.id, first.id, second.id])
  }
  @Test func cover_generation_change_fetches_visible_covers_again_without_an_item_change()
    async throws
  {
    let item = screenItem()
    let state = LibraryScreenState(input: .init(source: .KAVITA, browseContextKey: "kavita", items: [item]))
    let environment = ScreenTestCoverGeneration()
    let version = Mutex(0)
    var signaled: [String] = []
    state.coverURL = { _, _ in nil }
    state.prefetchKey = { item, _ in "\(item.id):coverv=\(version.withLock { $0 })" }
    state.onCoverVisible = { item, _ in signaled.append(item.id) }
    let mount = ScreenTestMount(ScreenTestGenerationHost(state: state, environment: environment))
    defer { mount.close() }
    try await mount.settle { signaled.count == 1 }
    version.withLock { $0 = 1 }
    environment.value = 1
    try await mount.settle { signaled.count == 2 }
    #expect(signaled == [item.id, item.id])
  }
}
@MainActor @Observable private final class ScreenTestCoverGeneration { var value: Int64 = 0 }
private struct ScreenTestGenerationHost: View {
  let state: LibraryScreenState
  let environment: ScreenTestCoverGeneration
  var body: some View {
    LibraryScreen(state: state).environment(\.libraryCoverGeneration, environment.value)
  }
}
#endif

@MainActor struct LibraryScreenPerformanceTests {
  @Test func offsetChangesDoNotInvalidateRailOrTopBar() {
    var input = LibraryScreenInput(
      source: .KAVITA, browseContextKey: "letters",
      items: [screenItem("a", title: "Alice"), screenItem("b", title: "Batman")])
    input.sortMode = .TITLE
    let screen = LibraryScreenState(input: input)
    screen.reportViewport(position: .init(index: 1), visible: [1, 2], scrolling: true)
    let changed = Mutex(false)
    withObservationTracking {
      _ = screen.activeLetter
      _ = screen.scrolled
      _ = screen.visibleIndices
      _ = screen.scrollingForward
    } onChange: {
      changed.withLock { $0 = true }
    }
    screen.reportViewport(position: .init(index: 1, offset: 3), visible: [1, 2], scrolling: true)
    #expect(!changed.withLock { $0 })
    #expect(screen.scrolled && screen.activeLetter == "A")
    screen.reportViewport(position: .init(index: 2), visible: [2], scrolling: true)
    #expect(changed.withLock { $0 })
    #expect(screen.activeLetter == "B")
    screen.reportViewport(position: .init(), visible: [0, 1], scrolling: false)
    #expect(!screen.scrolled && screen.activeLetter == nil)
  }

  @Test func sortAndCountCachesFollowThePagingWindow() async throws {
    struct Source: LibraryGridRootsPagingSource {
      func invalidations() -> AsyncThrowingStream<Void, Error> {
        AsyncThrowingStream { $0.finish() }
      }
      func load(key: Int?, loadSize: Int) async throws -> LibraryGridRootsPage {
        .init(data: [screenItem("first", issues: 2)], prevKey: nil, nextKey: nil,
              itemsBefore: 0, itemsAfter: 0)
      }
    }
    let window = LibraryGridPagingWindow(config: .init(sortMode: .LAST_READ)) { Source() }
    let input = LibraryScreenInput(source: .KAVITA, browseContextKey: "window")
    let screen = LibraryScreenState(input: input, paging: window)
    #expect(!screen.availableSortModes.contains(.ISSUE_COUNT))
    // A missing total is not an empty catalogue. Only an explicit zero hides the menu.
    #expect(screen.gridHeading()?.title == "All books")
    #expect(screen.gridHeading()?.count == "0")
    #expect(screen.gridHeading()?.choices.count == 4)
    try await window.refresh()
    #expect(screen.availableSortModes.contains(.ISSUE_COUNT))
    #expect(screen.gridHeading()?.count == "1")
    screen.reportViewport(position: .init(index: 1), visible: [1], scrolling: true)
    #expect(screen.availableSortModes.contains(.ISSUE_COUNT))
    #expect(screen.gridHeading()?.count == "1")
    #expect(screen.sortComputations == 2 && screen.headingComputations == 2)
  }

  @Test func scrollAndUnrelatedUpdatesReuseSortAndCountWork() {
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "cache", items: [screenItem()])
    input.totalItemCount = 10000
    let screen = LibraryScreenState(input: input)
    let locale = Locale(identifier: "en_US")
    for offset in 0..<100 {
      screen.reportViewport(position: .init(index: 1, offset: offset), visible: [1], scrolling: true)
      #expect(!screen.availableSortModes.contains(.PAGES))
      #expect(screen.gridHeading(locale: locale)?.count == "10,000")
    }
    input.fadeReadItems = true
    screen.update(input)
    #expect(!screen.availableSortModes.contains(.ISSUE_COUNT))
    #expect(screen.gridHeading(locale: locale)?.title == "All books")
    #expect(screen.sortComputations == 1 && screen.headingComputations == 1)

    input.pageCounts = [screenItem().id: 1234]
    screen.update(input)
    #expect(screen.availableSortModes.contains(.PAGES))
    #expect(screen.lengthLabel(for: screenItem(), locale: locale) == "1,234 pages")
    #expect(screen.sortComputations == 2)
    input.items = [screenItem(issues: 3)]
    screen.update(input)
    #expect(screen.availableSortModes.contains(.ISSUE_COUNT))
    #expect(screen.sortComputations == 3)
    input.items = []
    input.sortMode = .ISSUE_COUNT
    screen.update(input)
    #expect(screen.availableSortModes.contains(.ISSUE_COUNT))
    #expect(!screen.availableSortModes.contains(.PAGES))
    #expect(screen.sortComputations == 4)
    input.sortMode = .PAGES
    screen.update(input)
    #expect(screen.availableSortModes.contains(.PAGES))
    #expect(screen.sortComputations == 5)
    input.filters = .init(tags: ["History"])
    screen.update(input)
    #expect(screen.gridHeading(locale: locale)?.count == "0 of 10,000")
    #expect(screen.headingComputations == 2)
    input.items = [screenItem()]
    input.totalItemCount = 2000
    screen.update(input)
    #expect(screen.gridHeading(locale: locale)?.count == "1 of 2,000")
    #expect(screen.gridHeading(locale: Locale(identifier: "de_DE"))?.count == "1 of 2.000")
    #expect(screen.headingComputations == 4)
    input.searchQuery = "a"
    screen.update(input)
    #expect(screen.gridHeading(locale: locale)?.count == "1")
    input.catalogCountKnown = false
    screen.update(input)
    #expect(screen.gridHeading(locale: locale)?.count == nil)
    #expect(screen.headingComputations == 6)
  }

  @Test func cellEqualityIncludesDrawingAndActionsAndIgnoresUnshownMetadata() {
    var book = screenItem(title: "Island", format: .EPUB)
    book.bookMetadata = .init(author: "Lee", genres: ["Poetry"])
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "cell", items: [book])
    let screen = LibraryScreenState(input: input)
    func cell() -> LibraryGridCoverCard { LibraryGridCoverCard(item: book, state: screen) }
    let initial = cell()
    book.description = "Only on the book page"
    book.bookMetadata?.genres = ["History"]
    input.items = [book]
    screen.update(input)
    #expect(cell() == initial)
    book.bookMetadata?.author = "Dee"
    #expect(cell() != initial)
    book.bookMetadata?.author = "Lee"
    book.coverUrl = "cover"
    #expect(cell() != initial)
    book.coverUrl = nil
    input.ratings[book.id] = ratingBadgeState(7)
    screen.update(input)
    #expect(cell() != initial)
    input.ratings = [:]
    input.actionContext.downloadableItemIds = [book.id]
    screen.update(input)
    let selectable = cell()
    #expect(selectable != initial)
    #expect(selectable.model.menu == screen.menuEntries(for: book))
    screen.startSelection()
    let unselected = cell()
    #expect(unselected != selectable)
    screen.toggle(book)
    #expect(cell() != unselected)
    screen.closeSelection()
    input.actionContext = .init(progressByItemId: [book.id: .init(label: "42%", fraction: 0.42)])
    screen.update(input)
    #expect(cell() != initial)
    #expect(cell().metaLabel == "42%")
  }
}
