#if os(macOS)
import AppKit
import CoreModel
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureLists

@MainActor struct ListFlightRenderTests {
  @Test func graphiteStageFromDrawerToGrid() async throws {
    let f = ListsBrowseTest()
    let names = ["Juniper", "Moonrise", "Copper Hill", "A Long Voyage", "Star Courier", "North Star"]
    let books = names.enumerated().map { index, name in listBook(String(index)).copy { $0.title = name } }
    let items = ModelStringMap(books.map { ($0.id, $0) })
    let list = testList(name: "Winter reading", entries: books.enumerated().map {
      $0.element.toUserListEntry(position: $0.offset, addedAtEpochMillis: 1)
    })
    let drawer = try ListsScreenState(catalog: f.catalog(own: [f.wantToRead, f.smart, list,
      f.list("later", "On the road", .User, 2)], servers: []), itemsById: items, actions: listsScreenActions())
    let page = try UserListPageState(list: list, books: list.books(items, [:]),
      onOpenBook: { _ in }, onEdit: {}, onAddBooks: {}, onFilters: { _ in })
    let flight = ListFlight()
    let art = ListFolderArt(cover: libraryListCover)
    let key = ListFolderKey(list.id, "all")
    let capture = LoopListsOverviewRenderTests()
    func scene(_ open: Bool, pause: Bool = true) -> some View {
      var stage = ListFlightStage(flight: flight, open: open ? page : nil, art: art,
        backEnabled: open, back: {}) {
        AppBackground {
          ListsScreen(state: drawer, contentTopInset: .zero, art: art, searchQuery: .constant(""))
        }.safeAreaInset(edge: .top, spacing: .zero) {
          Text("Lists").loopText(LoopType.connectionTitle)
            .frame(maxWidth: .infinity, minHeight: LoopListPageStyle.barHeight, alignment: .leading)
            .padding(.horizontal, AppLayout.gutter)
        }
      } page: { shown in
        UserListPage(state: shown, contentTopInset: .zero, cellSizeDp: 96, art: art,
          onSetOrder: { _ in }, onSetHideFinished: { _ in }, onScrolledChanged: { _ in },
          onRename: { _, _ in }, onDelete: {})
      }
      stage.still = pause ? 0 : nil
      return stage.frame(width: 393, height: 852).appTheme(DesignTokens.graphite)
        // There is no flight with Reduce Motion, which GitHub's Mac has on.
        .environment(\._accessibilityReduceMotion, false)
    }

    let host = NSHostingView(rootView: scene(false))
    let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 393, height: 852),
                          styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    defer { window.orderOut(nil); window.contentView = nil }
    window.orderFront(nil)
    func draw() async throws {
      host.layoutSubtreeIfNeeded()
      try await Task.sleep(for: .milliseconds(120))
      host.layoutSubtreeIfNeeded()
      host.displayIfNeeded()
    }
    try await draw()
    let slot = try #require(flight.folders[key])
    flight.tap(key)
    host.rootView = scene(true)
    try await draw()
    let plan = try #require(flight.plan)
    #expect(plan.folder == slot.frame)
    #expect(plan.covers.count == 3)
    let name = try #require(plan.name)
    #expect(abs(name.to.minX - appGutter()) < 0.5)
    #expect(plan.sheetTravel > 0)
    for step in [0, 1, 15, 35, 60, 85, 99, 100] {
      flight.standStill(at: CGFloat(step) / 100)
      try await draw()
      try capture.snapshot(host, "flight-\(step)-graphite")
    }
    // Disarm the pause before changing the route, and keep the window
    // visible while other hosted tests are also opening their windows.
    window.level = .floating
    window.orderFront(nil)
    host.rootView = scene(true, pause: false)
    flight.settle(page)
    try await draw()
    try capture.snapshot(host, "flight-landed-graphite")
    for cover in plan.covers {
      let end = try #require(flight.page.covers[textKey(cover.itemID)])
      #expect(abs(end.minX - cover.to.minX) < 0.5 && abs(end.minY - cover.to.minY) < 0.5)
      #expect(abs(end.width - cover.to.width) < 0.5)
    }

    // Exercise the real SwiftUI completion path in the same retained host.
    host.rootView = scene(false, pause: false)
    try await draw()
    for _ in 0..<25 where flight.shown != nil { try await draw() }
    #expect(flight.shown == nil, "Presentation: \(String(describing: flight.presentedProgress))")
    #expect(!flight.isFlying)
    #expect(flight.plan == nil)
    #expect(flight.spring == nil)
    #expect(flight.progress == 0)
    #expect(flight.folders[key] == slot)
    flight.tap(key)
    host.rootView = scene(true, pause: false)
    try await draw()
    for _ in 0..<25 where flight.focus != .name { try await draw() }
    #expect(flight.shown === page && !flight.isFlying && flight.plan == nil)
    #expect(flight.focus == .name)

    // Reopened from the list's other folder halfway back: the window grows out of that folder. It must not go on
    // closing from where the old one was. A busy Mac can miss the middle of the way, then it opens and closes again.
    let recent = ListFolderKey(list.id, "recent")
    flight.folders[recent] = slot
    flight.reportBooks(page.flightIDs, for: recent)
    var left: CGFloat = 0
    for _ in 0..<12 where left < 0.2 {
      host.rootView = scene(false, pause: false)
      for _ in 0..<400 where flight.shown != nil && (flight.presentedProgress ?? 1) > 0.9 {
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(4))
      }
      left = flight.presentedProgress ?? 0
      if left < 0.2 {
        for _ in 0..<25 where flight.shown != nil { try await draw() }
        flight.tap(key)
        host.rootView = scene(true, pause: false)
        for _ in 0..<25 where flight.focus != .name { try await draw() }
      }
    }
    try #require(left >= 0.2)
    flight.tap(recent)
    host.rootView = scene(true, pause: false)
    var seen: [CGFloat] = []
    for _ in 0..<800 where flight.focus != .name {
      host.layoutSubtreeIfNeeded()
      try await Task.sleep(for: .milliseconds(4))
      if flight.plan?.origin == recent, let value = flight.presentedProgress { seen.append(value) }
    }
    // The restart may still carry what `presented` counts as landed (0.0005, under half a point). A busy Mac can sample it.
    let grows = zip(seen, seen.dropFirst()).allSatisfy { $1 >= $0 - 0.0005 }
    #expect(!seen.isEmpty && grows, "Left at \(left), then \(seen.prefix(8))")
    #expect(flight.focus == .name && flight.plan == nil)
  }
}
#endif
