#if os(macOS) && DEBUG
import AppKit
import CoreModel
import FeatureLibrary
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureLists

@MainActor struct ListPageWideRenderTests {
  @Test func reopeningWhileClosingKeepsTheMeasuredPileAndItsReadAction() async throws {
    let flight = ListFlight()
    let art = ListFolderArt(cover: libraryListCover)
    let page = try ListFlightTests().page()
    let size = CGSize(width: 1180, height: 820)
    var opened: String?
    page.onOpenBook = { opened = $0.entry.itemId }
    func scene(_ open: UserListPageState?) -> some View {
      var stage = ListFlightStage(flight: flight, open: open, art: art, backEnabled: true, back: {}) {
        EmptyView()
      } page: { shown in
        UserListPage(state: shown, contentTopInset: .zero, art: art,
          onSetOrder: { _ in }, onSetHideFinished: { _ in }, onScrolledChanged: { _ in },
          onRename: { _, _ in }, onDelete: {})
      }
      // Freeze the closing spring so the second tap cannot race its completion on a busy Mac.
      if open == nil { stage.still = 0.5 }
      return stage.frame(width: size.width, height: size.height).appTheme(DesignTokens.graphite)
        // There is no flight with Reduce Motion, which GitHub's Mac has on.
        .environment(\._accessibilityReduceMotion, false)
    }
    let host = NSHostingView(rootView: scene(page))
    let window = NSWindow(contentRect: CGRect(origin: .zero, size: size),
                          styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    defer { window.orderOut(nil); window.contentView = nil }
    window.orderFront(nil)
    func drawUntil(_ ready: () -> Bool) async throws {
      for _ in 0..<100 where !ready() {
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(40))
      }
      try #require(ready())
    }
    try await drawUntil { flight.page.pane != nil && page.pane.applied != nil }
    let front = try #require(page.pane.page.front?.item.id)
    let width = page.pane.page.metrics.width
    host.rootView = scene(nil)
    try await drawUntil { flight.isFlying && flight.progress == 0.5 }
    #expect(flight.shownPage(for: "different") == nil)
    let reopened = try #require(flight.shownPage(for: page.list.id))
    host.rootView = scene(reopened)
    try await drawUntil { !flight.isFlying && flight.focus == .name }
    #expect(flight.shown === page && flight.page.pane?.pane === reopened.pane)
    #expect(width > 0 && reopened.pane.page.metrics.width == width)
    #expect(reopened.pane.page.front?.item.id == front)
    reopened.pane.page.readFront()
    #expect(opened == front)
  }

  @Test func theGridStaysPutThroughSelectionAndTurns() async throws {
    for theme in [DesignTokens.paper, DesignTokens.graphite] {
      try await render(theme)
    }
  }

  private func render(_ theme: AppTheme) async throws {
    let size = CGSize(width: 1180, height: 820)
    let insets = EdgeInsets(top: 24, leading: 92, bottom: 20, trailing: 0)
    let flight = ListFlight()
    flight.bounds = CGRect(origin: .zero, size: size)
    let key = ListFlightTests().key
    flight.folders[key] = ListFlightTests().place()
    flight.reportBooks(["0", "1", "2"], for: key)
    flight.tap(key)
    let probe = ListPageBodyProbe()
    var first: CGRect?
    let space = flight.space
    let list = try LoopListPageRenderTests().page(.User, count: 48, prepared: { flight.request($0) },
      cover: { item in
        AnyView(libraryListCover(item).onGeometryChange(for: CGRect.self) { $0.frame(in: .named(space)) } action: {
          if item.id == "0" { first = $0 }
        })
      })
    let state = try #require(flight.shown)
    let pane = state.pane
    func scene(_ width: CGFloat, scale: CGFloat = 1, rtl: Bool = false) -> some View {
      list.environment(\.listFlight, flight).environment(\.listPagePlaces, flight.page)
        .environment(\.listPageInsets, insets).environment(\.loopRailVisible, true)
        .environment(\.listPageBody, probe).environment(\.phonePreviewScale, scale)
        .coordinateSpace(name: space)
        .frame(width: width, height: size.height).appTheme(theme)
        .environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
    }
    let host = NSHostingView(rootView: scene(size.width))
    let window = NSWindow(contentRect: flight.bounds, styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    defer { window.orderOut(nil); window.contentView = nil }
    window.orderFront(nil)
    func draw() async throws {
      host.layoutSubtreeIfNeeded()
      try await Task.sleep(for: .milliseconds(180))
      host.layoutSubtreeIfNeeded()
      host.displayIfNeeded()
    }
    func save(_ stage: String) throws {
      try LoopListsOverviewRenderTests().snapshot(host, "wide-\(stage)-\(theme.id.rawValue)", directory: "loop-list-page")
    }
    try await draw()
    for _ in 0..<8 where !flight.ready { try await draw() }
    #expect(flight.ready && !flight.colorUnderClock)
    flight.measured()
    let plan = try #require(flight.plan)
    #expect(plan.name == nil && plan.covers.map(\.itemID) == ["1", "2"])
    flight.land(try #require(flight.spring))
    try await draw()
    try save("open")
    #expect(!flight.colorUnderClock && !flight.page.scrolled)
    #expect(pane.page.front?.item.id == "1")
    #expect(pane.page.books.map(\.item.id) == (1...12).map(String.init))
    let before = try #require(first)
    state.select(["0"])
    try await draw()
    try save("picked")
    let picked = try #require(first)
    #expect(abs(before.minY - picked.minY) <= 1 && abs(before.minX - picked.minX) <= 1)
    state.select(nil)
    try await draw()
    let builds = probe.gridEvaluations
    pane.page.pile.turnBy(3)
    for _ in 0..<15 where pane.page.pile.isMoving { try await draw() }
    #expect(pane.page.front?.item.id == "4" && !pane.page.pile.isMoving)
    #expect(builds > 0 && probe.gridEvaluations == builds)
    print("Wide list \(theme.id.rawValue) grid evaluations during turn: \(probe.gridEvaluations - builds)")
    pane.hidden = true
    try await draw()
    try save("hidden")
    #expect(pane.page.fold.isUp && pane.page.metrics.width == size.width - insets.leading)
    let wider = try #require(first)
    #expect(wider.minX < before.minX)
    flight.swipe(0.1, reduced: false)
    let returnBook = try #require(flight.plan?.covers.first)
    #expect(returnBook.itemID == "4" && returnBook.index == 0 && abs(returnBook.to.width - 34) < 0.01)
    flight.release(commit: false, velocity: 0, reduced: false) { Issue.record("Unexpected Back") }
    flight.land(try #require(flight.spring))

    let narrow: CGFloat = 800
    window.setContentSize(CGSize(width: narrow, height: size.height))
    host.rootView = scene(narrow)
    try await draw()
    try save("narrow")
    #expect(flight.page.pane == nil && !flight.colorUnderClock)
    state.select(["1"])
    try state.setNarrowing(.init(formats: [.CBZ]))
    window.setContentSize(size)
    host.rootView = scene(size.width)
    try await draw()
    #expect(pane.hidden && pane.page.fold.isUp && flight.page.pane != nil)
    #expect(state.selection == ["1"] && !state.narrowing.isEmpty)
    state.select(nil)
    pane.hidden = false
    try await draw()
    #expect(!pane.page.fold.isUp && pane.page.front?.item.id == "4")
    host.rootView = scene(size.width, scale: 1.25, rtl: true)
    try await draw()
    try save("rtl")
    #expect(flight.page.pane != nil)
    host.rootView = scene(size.width, scale: 1.3)
    try await draw()
    #expect(flight.page.pane == nil)
  }
}
#endif
