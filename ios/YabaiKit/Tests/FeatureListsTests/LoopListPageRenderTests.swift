#if os(macOS)
import AppKit
import CoreModel
import FeatureLibrary
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureLists

@MainActor struct LoopListPageRenderTests {
  private func page(_ kind: UserListKind, count: Int = 12, selecting: Bool = false,
                    prepared: (UserListPageState) -> Void = { _ in },
                    cover: ListCover? = nil, scrolled: @escaping (Bool) -> Void = { _ in }) throws -> UserListPage {
    let names = ["The Lantern", "Night Crossing", "Juniper", "Copper Hill", "The Last Train", "Star Courier",
                 "Sea Glass", "Moonrise", "The Voyage", "Salt Wind", "Pale Fire", "North Star"]
    let catalog = (0..<count).map { index in
      listBook(String(index)).copy {
        $0.title = names[index % names.count]
        $0.pageCount = 128
      }
    }
    var list = testList(name: "Winter reading", kind: kind, entries: catalog.enumerated().map {
      $0.element.toUserListEntry(position: $0.offset, addedAtEpochMillis: Int64(count - $0.offset))
    })
    switch kind {
    case .Smart:
      list.name = "Short adventures"
      list.order = .DateAdded
      list.smart = .init(rules: .init(rules: [
        .init(field: .Genre, operator: .AnyOf, values: ["Adventure"]),
        .init(field: .Pages, operator: .Under, high: 200),
        .init(field: .Language, operator: .AnyOf, values: ["English"])
      ]))
    case .ServerReadingList:
      list.name = "Eclipse War"
      list.server = .init(sourceType: .KAVITA, remoteId: "1", isOwned: false)
    case .Finished:
      list.name = "Finished"
      list.order = .DateAdded
    default:
      if count > 0 { list.description = "For the long evenings ahead." }
    }
    let progress = ItemProgressSummary(label: "25%", fraction: 0.25, currentPage: 32, pageCount: 128)
    let books = list.books(ModelStringMap(catalog.map { ($0.id, $0) }), ["0": finished(), "1": progress])
    let ratings = ModelStringMap(catalog.enumerated().map { ($0.element.id, ratingBadgeState(10 - $0.offset % 5)) })
    let state = try UserListPageState(list: list, books: books, ratingByItemId: kind == .Finished ? ratings : [:],
      canSelect: true, allowsBookChanges: { $0.takesBooksByHand }, onOpenBook: { _ in },
      onEdit: {}, onAddBooks: {}, onFilters: { _ in })
    if selecting { state.select(["0", "2"]) }
    prepared(state)
    return UserListPage(state: state, contentTopInset: .zero, cover: cover,
      onSetOrder: { _ in }, onSetHideFinished: { _ in },
      keepDownloadedLine: try list.downloadLine(itemsById: [:], progress: [:], onDevice: []),
      onScrolledChanged: scrolled, onRename: { _, _ in }, onDelete: {}, selectionActions: .init(state: state, onMoveToTop: { _ in }, onRemove: { _ in }))
  }

  @Test func pages() async throws {
    let capture = LoopListsOverviewRenderTests()
    for theme in [DesignTokens.graphite, DesignTokens.paper] {
      let phone = CGSize(width: 393, height: 852)
      let variants: [(String, UserListKind)] = [
        ("own", .User), ("smart", .Smart), ("server", .ServerReadingList), ("finished", .Finished),
        ("empty", .User), ("selection", .User), ("accessibility", .User), ("landscape", .User)
      ]
      for (name, kind) in variants {
        let type: DynamicTypeSize = name == "accessibility" ? .accessibility1 : .large
        let view = try page(kind, count: name == "empty" ? 0 : 12, selecting: name == "selection")
          .environment(\.phonePreviewScale, type.phoneBodyPoints / 17).dynamicTypeSize(type)
        try await capture.capture(view, "page-\(name)-\(theme.id.rawValue)",
          size: name == "landscape" ? CGSize(width: 852, height: 393) : phone, theme: theme)
      }
    }
  }

  @Test func scrolledSelection() async throws {
    var crossed = false
    let list = try page(.User, count: 100, selecting: true, scrolled: { crossed = $0 })
    let view = ScrollViewReader { reader in
      list.task {
        try? await Task.sleep(for: .milliseconds(100))
        reader.scrollTo(textKey("book:3"), anchor: .top)
      }
    }
    try await LoopListsOverviewRenderTests().capture(view, "scrolled-selection")
    #expect(crossed)
  }

  @Test func longPageOnlyRequestsVisibleJackets() async throws {
    var requested = Set<String>()
    let view = try page(.User, count: 500, cover: { item in
      requested.insert(item.id)
      return libraryListCover(item)
    })
    try await LoopListsOverviewRenderTests().capture(view, "page-window")
    #expect(requested.contains("1") && requested.count < 30)
  }

  @Test func pageCoversDrawerForAccessibilityWithoutRemovingIt() async throws {
    // A Mac test host without an accessibility client exposes no AX children.
    // Check the modifiers on the retained drawer, then exercise the actual stack.
    let source = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent()
      .appendingPathComponent("Sources/FeatureLists/ListFlightStage.swift")
    let overlay = try String(contentsOf: source, encoding: .utf8)
    #expect(overlay.contains("drawer.accessibilityHidden(covered).allowsHitTesting(!covered || closing)"))
    var departures = 0
    var pageOnScreen = false
    let flight = ListFlight()
    let state = try UserListPageState(list: testList(), books: [], onOpenBook: { _ in },
      onEdit: {}, onFilters: { _ in })
    func scene(_ open: Bool) -> some View {
      ListFlightStage(flight: flight, open: open ? state : nil, art: .init(cover: libraryListCover), backEnabled: false, back: {}) {
        AppIconButton(.Add, label: "Drawer sentinel") {}.onDisappear { departures += 1 }
      } page: { _ in
        AppIconButton(.ArrowBack, label: "Page sentinel") {}
          .onAppear { pageOnScreen = true }.onDisappear { pageOnScreen = false }
      }.frame(width: 393, height: 852).environment(\._accessibilityReduceMotion, true)
    }
    let host = NSHostingView(rootView: scene(false))
    let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 393, height: 852),
                          styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    defer { window.orderOut(nil); window.contentView = nil }
    window.orderFront(nil)
    for open in [false, true, false] {
      host.rootView = scene(open)
      host.layoutSubtreeIfNeeded()
      try await Task.sleep(for: .milliseconds(100))
      #expect(pageOnScreen == open)
      #expect(departures == 0)
    }
  }
}
#endif

#if os(macOS) && DEBUG
extension LoopListPageRenderTests {
  @Test func twoLayersScrollWithoutRebuildingThePage() async throws {
    for theme in [DesignTokens.paper, DesignTokens.graphite] {
      for count in [48, 0, 2] {
        try await drawLayers(theme: theme, count: count)
      }
    }
  }

  private func drawLayers(theme: AppTheme, count: Int) async throws {
    let size = CGSize(width: 393, height: 852)
    let insets = EdgeInsets(top: 54, leading: 0, bottom: 34, trailing: 0)
    let bar = insets.top + LoopListPageStyle.barHeight
    let flight = ListFlight()
    flight.bounds = CGRect(origin: .zero, size: size)
    let probe = ListPageBodyProbe()
    let list = try page(.User, count: count, prepared: { flight.settle($0) })
    let places = flight.page
    let host = NSHostingView(rootView: list
      .environment(\.listFlight, flight).environment(\.listPagePlaces, places)
      .environment(\.listPageInsets, insets).environment(\.listPageBody, probe)
      .coordinateSpace(name: flight.space)
      .frame(width: size.width, height: size.height).appTheme(theme))
    let window = NSWindow(contentRect: flight.bounds, styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    defer { window.orderOut(nil); window.contentView = nil }
    window.orderFront(nil)
    func draw() async throws {
      host.layoutSubtreeIfNeeded()
      try await Task.sleep(for: .milliseconds(150))
      host.layoutSubtreeIfNeeded()
      host.displayIfNeeded()
    }
    func save(_ stage: String) throws {
      try LoopListsOverviewRenderTests().snapshot(host, "\(stage)-\(theme.id.rawValue)", directory: "loop-list-page")
    }
    func scrollView(_ view: NSView) -> NSScrollView? {
      if let scroll = view as? NSScrollView { return scroll }
      for child in view.subviews {
        if let scroll = scrollView(child) { return scroll }
      }
      return nil
    }
    try await draw()
    try save(count == 0 ? "empty" : count == 2 ? "short" : "open")
    #expect(flight.colorAtTop == (count > 0) && !places.scrolled)
    guard count > 0 else { return }
    let scroll = try #require(scrollView(host))
    func move(_ y: CGFloat) async throws {
      scroll.contentView.scroll(to: CGPoint(x: 0, y: y))
      scroll.reflectScrolledClipView(scroll.contentView)
      try await draw()
    }
    let name = try #require(places.name)
    let top = try #require(places.sheetTop)
    let distance = top - bar
    #expect(distance > 0)
    let initial = probe.evaluations
    if count > 2 {
      try await move(distance / 2)
      try save("half")
      #expect(!places.scrolled)
      let held = try #require(places.name)
      #expect(abs(held.minY - name.minY) <= 1)
      let halfway = try #require(places.sheetTop)
      #expect(abs(top - halfway - distance / 2) <= 1)
    }
    try await move(distance)
    try save(count == 2 ? "short-up" : "up")
    #expect(places.scrolled && flight.colorAtTop)
    let up = try #require(places.sheetTop)
    #expect(abs(up - bar) <= 1)
    if count > 2 {
      try await move(distance + 100)
      try save("pinned")
      #expect(places.scrolled && flight.colorUnderClock)
    }
    try await move(0)
    #expect(probe.evaluations == initial && initial > 0)
    #expect(!places.scrolled)
    let before = try #require(places.covers[textKey("0")])
    flight.shown?.select(["0"])
    try await draw()
    let after = try #require(places.covers[textKey("0")])
    #expect(abs(before.minY - after.minY) <= 1)
  }
}
#endif
