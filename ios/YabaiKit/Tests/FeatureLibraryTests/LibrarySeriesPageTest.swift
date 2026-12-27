import CoreCommon
import CoreModel
import Foundation
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureLibrary

@MainActor struct LibrarySeriesPageTest {
  private func makePage(_ input: LibraryScreenInput, scope: TaskScope) -> LibrarySeriesPageState {
    .init(key: "library::Story", screen: LibraryScreenState(input: input), scope: scope)
  }

  @Test(arguments: [1, 2, 24, 25, 1300])
  func firstOrderAndProgress(_ count: Int) async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let issues = stackIssues(count)
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "story", items: issues)
    input.pageCounts = ["1": 250]
    let visit = makePage(input, scope: scope)
    let screen = visit.screen
    let source = Array(issues.reversed())
    let first = visit.update(issues: source, input: input, unreadFirst: true)
    #expect(screen.loading && screen.itemCount == 0 && visit.page.isLoading)
    try await first.value
    #expect(visit.issues == issues)
    #expect(visit.page.words.count == min(count, 12))
    #expect(visit.page.front?.pageCount == 250)
    #expect(visit.page.words.first?.series?.count == (count <= 24 ? count : nil))
    #expect(screen.gridItems == issues && !screen.loading)
    #expect(screen.gridHeading() == .init(title: "Issues", count: libraryIntegerLabel(count, locale: .current)))
    input.actionContext.progressByItemId = ["1": .init(label: "Finished", fraction: 1)]
    try await visit.update(issues: source, input: input, unreadFirst: true).value
    #expect(visit.page.front?.item.id == (count == 1 ? "1" : "2"))
    #expect(visit.page.words.count == min(count, 12))
    #expect(screen.gridItems.last?.id == "1")
    #expect(screen.renderedItems == issues)
  }

  @Test func selectionTracksTheDisplayedIssuesDuringASameSizeRefresh() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let issues = stackIssues(4)
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "story", items: Array(issues.prefix(3)))
    input.selectAnyItem = true
    let visit = makePage(input, scope: scope)
    let screen = visit.screen
    try await visit.update(issues: input.items, input: input, unreadFirst: true).value
    screen.startSelection()
    input.items = Array(issues.dropFirst())
    let refresh = visit.update(issues: input.items, input: input, unreadFirst: true)
    screen.selectAll()
    #expect(screen.selectedIds == screen.gridItems.map(\.id))
    #expect(!screen.canSelect(issues[3]))
    try await refresh.value
    #expect(screen.selectedIds == ["2", "3"])
    screen.selectAll()
    #expect(screen.selectedIds == ["2", "3", "4"] && screen.gridItems == input.items)
    input.actionContext.progressByItemId = ["2": .init(label: "Read", fraction: 1)]
    let progress = visit.update(issues: input.items, input: input, unreadFirst: true)
    #expect(screen.gridItems == input.items && !screen.loading)
    try await progress.value
    #expect(screen.gridItems.last?.id == "2" && screen.renderedItems == input.items)
  }

  @Test func restoredPicksWaitForTheirIssues() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "story", items: stackIssues(3))
    input.selectAnyItem = true
    let visit = makePage(input, scope: scope)
    let screen = visit.screen
    let first = visit.update(issues: input.items, input: input, unreadFirst: true)
    #expect(screen.gridItems.isEmpty)
    screen.restoreSelection(["2"])
    #expect(screen.selectionMode && screen.selectedIds == ["2"])
    try await first.value
    #expect(screen.selectionMode && screen.selectedIds == ["2"] && screen.gridItems.count == 3)
  }

  @Test func gridAloneMovesAndThePileKeepsAllIssues() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let issues = stackIssues(7)
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "story", items: issues)
    input.sortMode = .TITLE
    input.selectAnyItem = true
    input.actionContext.progressByItemId = [
      "2": .init(label: "Read", fraction: 1), "5": .init(label: "Resume", fraction: 0.4)]
    let visit = makePage(input, scope: scope)
    let screen = visit.screen
    var read: [String] = []
    screen.callbacks.onItemSelected = { read.append($0.id) }
    let minutes: @Sendable (ReadableItem, ItemProgressSummary) -> Int64? = { _, _ in 1_500_000 }
    try await visit.update(issues: issues, input: input, unreadFirst: true, readingTimeLeftMillis: minutes).value
    let words = visit.page.words
    #expect(words.first?.facts.contains("25 min left") == true)
    #expect(words.first?.title == "Story" && words.first?.line == "Issue 5 of 7")
    #expect(!screen.railVisible && screen.item(at: 0)?.id == "5")
    visit.page.readFront()
    #expect(read == ["5"] && screen.input.items == issues)
    screen.startSelection()
    screen.selectAll()
    #expect(screen.selectedIds == issues.map(\.id))
    screen.closeSelection()
    var picked: LibrarySortMode?
    screen.callbacks.onSortModeChanged = { picked = $0 }
    let controls = screen.browseControls
    #expect(controls.label == "Unread first" && controls.catalogOrder == nil)
    #expect(controls.optionSections.first?.options.map(\.label) == ["Unread first", "Issue order"])
    controls.select(sectionID: "series", optionID: LibrarySeriesOrder.Number.mode.rawValue)
    #expect(picked == .SERIES)
    screen.reportViewport(position: .init(index: 6), visible: [6], scrolling: false)
    let change = visit.update(issues: issues, input: input, unreadFirst: false, readingTimeLeftMillis: minutes)
    #expect(screen.item(at: 0)?.id == "5")
    try await change.value
    screen.synchronizeBrowseControls(printed: false)
    #expect(controls.label == "Issue order" && controls.selected && controls.catalogOrder == nil)
    #expect(screen.scrollCommand?.position == .init(index: 1))
    #expect(screen.gridItems == issues && visit.page.words == words)
    input.filters = .init(formats: [.CBZ])
    input.items = Array(issues.prefix(3))
    try await visit.update(issues: issues, input: input, unreadFirst: true, readingTimeLeftMillis: minutes).value
    #expect(screen.gridHeading() == .init(title: "Issues", count: "3"))
    #expect(visit.page.words == words)
    input.searchQuery = "story"
    try await visit.update(issues: issues, input: input, unreadFirst: true, readingTimeLeftMillis: minutes).value
    #expect(screen.gridItems == input.items && screen.holdsFold)
    #expect(screen.gridHeading() == .init(title: "Results", count: "3"))
    #expect(visit.page.words == words)
    visit.page.pile.show(1)
    visit.page.bookIsClosed()
    #expect(visit.page.front?.item.id == "5")
  }

  @Test func seriesSearchAndHeadingWords() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let issues = stackIssues(12).map { item in item.copy { $0.title = "Story" } }
    let panel = LibrarySearchPanelState(query: "12", source: .KAVITA, sourceItems: issues,
                                        results: issues, contextTitle: "Story", isSeriesBrowseActive: true)
    #expect(panel.model.placeholder == "Title or number" && panel.model.tagPool.isEmpty)
    #expect(panel.resultsHeading == "Issues" && panel.showAllLabel == "Show all 12")
    let last = try #require(issues.last)
    let row = LibrarySearchResultRow(item: last, query: "12", preferIssueLabels: panel.preferIssueLabels) {}
    #expect(row.title == "Issue 12")
    for kind in [LibrarySeriesKind.Volumes, .Books] {
      let item = ReadableItem(id: "1", sourceType: .KAVITA, libraryId: "library", title: "Story",
        format: kind == .Books ? .EPUB : .CBZ, comicMetadata: kind == .Books ? nil : .init(series: "Story", issueNumber: "v1"))
      let input = LibraryScreenInput(source: .KAVITA, browseContextKey: "kind", items: [item])
      let visit = makePage(input, scope: scope)
      try await visit.update(issues: [item], input: input, unreadFirst: false).value
      #expect(visit.screen.gridHeading() == .init(title: kind.plural, count: "1"))
      #expect(visit.screen.browseControls.label == (kind == .Volumes ? "Volume order" : "Issue order"))
    }
  }
}

extension LibraryFoldMetricsTest {
  @Test func roomForBackShiftsTheFoldedCoverOnly() {
    for size: Float in [1, 2] {
      let plain = libraryFoldMetrics(width: 390, height: 844, statusBar: 47, fontScale: size)
      var inset = plain
      inset.leadingRoom = foldBackRoom
      #expect(plain.range == inset.range)
      for pose: Float in [0, 0.5, 1] {
        let a = plain.coverAt(pose)
        let b = inset.coverAt(pose)
        #expect(a.scale == b.scale && a.centerY == b.centerY)
        let shift = CGFloat(pileRamp(pose, 0.1, 1)) * 52
        #expect(abs(b.centerX - a.centerX - shift) < 0.001)
      }
    }
  }
}

#if os(macOS) && DEBUG
import AppKit

extension LibrarySeriesPageTest {
  @Test func mountedPhoneAndPaneKeepTheirFoldAndScrollingLeavesWordsAndTilesAsleep() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let issues = stackIssues(60).map { book in book.copy { $0.coverUrl = nil } }
    let input = LibraryScreenInput(source: .KAVITA, browseContextKey: "story", items: issues)
    let visit = makePage(input, scope: scope)
    try await visit.update(issues: issues, input: input, unreadFirst: true).value
    let screen = visit.screen
    let page = visit.page
    var slots = LibraryScreenSlots()
    slots.foldTools = { state, pane in
      AnyView(LibraryFoldTools(state: state, pane: pane,
        downloads: AnyView(AppIconButton(.Download, label: "Downloads") {}),
        leading: AnyView(AppIconButton(.ArrowBack, label: "Back to source library") {}),
        firstOption: LibraryMenuAction("Series details", icon: "pageY") {}) { EmptyView() })
    }
    var bodies: [String: Int] = [:]
    let probe = PileBodyProbe { bodies[$0, default: 0] += 1 }
    let view = LibraryScreen(state: screen, slots: slots)
      .environment(\.pileBody, probe)
      .environment(\.seriesTileBody, probe)
      .environment(\._accessibilityReduceMotion, true)
    let mount = ScreenTestMount(view.appTheme(DesignTokens.graphite))
    defer { if mount.window.contentView != nil { mount.close() } }
    try await mount.settle { page.metrics.width > 0 && screen.visibleIndices.contains(0) && !bodies.isEmpty }
    #expect(page.metrics.leadingRoom == 52 && page.fold.reduceMotion)
    let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/series-page")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    func capture(_ host: NSView, _ name: String) throws {
      host.layoutSubtreeIfNeeded()
      let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
      host.cacheDisplay(in: host.bounds, to: bitmap)
      let png = try #require(bitmap.representation(using: .png, properties: [:]))
      #expect(bitmap.pixelsWide > 0 && bitmap.pixelsHigh > 0)
      try png.write(to: directory.appendingPathComponent(name + ".png"))
    }
    try capture(mount.host, "phone")
    func scrollView(_ view: NSView) -> NSScrollView? {
      if let scroll = view as? NSScrollView { return scroll }
      for child in view.subviews {
        if let scroll = scrollView(child) { return scroll }
      }
      return nil
    }
    let scroll = try #require(scrollView(mount.host))
    func move(_ distance: CGFloat) {
      let clip = scroll.contentView
      clip.scroll(to: .init(x: 0, y: page.fold.range + distance))
      scroll.reflectScrolledClipView(clip)
      mount.host.layoutSubtreeIfNeeded()
    }
    move(600)
    try await mount.settle { screen.scrollPosition.index > 2 && page.fold.isUp }
    try capture(mount.host, "closed")
    let before = bodies
    #expect(before.keys.contains { $0.hasPrefix("tile-") })
    #expect(before["bar Story"] != nil && before["Story"] != nil)
    for step in 1...4 {
      let position = screen.scrollPosition
      move(600 + CGFloat(step * 2))
      try await mount.settle { screen.scrollPosition != position }
    }
    #expect(bodies == before)
    mount.window.setContentSize(.init(width: 1150, height: 760))
    try await mount.settle { page.metrics.width > 393 && page.metrics.width < 500 && !page.fold.isUp }
    // The books fade in beside the list.
    try await Task.sleep(for: .milliseconds(400))
    try capture(mount.host, "pane")
    screen.shelvesHidden = true
    try await mount.settle { page.metrics.width == 1150 && page.fold.isUp }
    #expect(screen.input.foldPage === page && page.metrics.leadingRoom == 52)
    screen.shelvesHidden = false
    try await mount.settle { page.metrics.width < 500 && !page.fold.isUp }
    mount.close()

    // A Mac never scales its text, so the largest text is looked at on the simulator.
    let accessible = ScreenTestMount(view.appTheme(DesignTokens.highContrast)
      .environment(\.layoutDirection, .rightToLeft))
    defer { accessible.close() }
    try await accessible.settle { page.metrics.width <= 393 && page.metrics.width > 0 }
    try capture(accessible.host, "rtl-contrast")
  }
}
#endif
