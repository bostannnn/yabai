#if os(macOS)
import AppKit
import CoreModel
import FeatureLibrary
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureLists

@MainActor struct LoopListsOverviewRenderTests {
  @Test func overviewAndSheets() async throws {
    let fixture = ListsBrowseTest()
    let catalog = fixture.catalog()
    let state = try ListsScreenState(catalog: catalog, actions: listsScreenActions())
    try state.setQuery("Book 0")
    try await capture(ListsScreen(state: state, contentTopInset: .zero), "listsearch")
    state.select([fixture.mine.id])
    state.tap(fixture.wantToRead)
    #expect(state.selectedLists.count == 2)
    try await capture(ListsScreen(state: state, contentTopInset: .zero), "several")
    let showing = WhatListsShowsState(catalog: catalog)
    try await capture(AppSheetLayout(title: "What Lists shows",
      subtitle: "On this device only. Nothing changes on the servers.", height: .content) {
        WhatListsShowsContent(state: showing, onShowingChange: { _ in }, onShowAgain: { _ in })
      } primaryAction: { LoopDoneButton {} }.environment(\.loopSheet, true), "visible")
    try await capture(AppSheetLayout(title: "New", height: .content) {
      ListsNewChoices(onNewList: {}, onNewSmart: {}, onImport: {})
    }.environment(\.loopSheet, true), "newmenu")
  }

  @Test func gridRespondsToWidth() async throws {
    let state = try ListsScreenState(catalog: ListsBrowseTest().catalog(), actions: listsScreenActions())
    let screen = ListsScreen(state: state, contentTopInset: .zero)
    try await capture(screen, "lists-compact")
    #expect(state.columns == 1)
    try await capture(screen, "lists-wide", size: CGSize(width: 1080, height: 730))
    #expect(state.columns == 3)
    let revision = state.revision
    try state.resizeGrid(columns: state.columns)
    #expect(revision == state.revision)
    #expect(state.overlaps)
    let largest = DynamicTypeSize.accessibility5
    try await capture(screen.environment(\.phonePreviewScale, largest.phoneBodyPoints / 17)
      .dynamicTypeSize(largest), "lists-wide-largest", size: CGSize(width: 1080, height: 730))
    #expect(state.columns == 3 && !state.overlaps)
    #expect(AppListFolderDefaults.tablet(accessibility: true).nameLines == nil)
  }

  @Test func drawers() async throws {
    let f = ListsBrowseTest()
    let done = f.list(UserListIds.Finished, "Finished", .Finished, 3).copy { $0.order = .DateAdded }
    let titles = ["Juniper", "Copper Hill", "A Long Voyage", "Star Courier", "Moonrise", "The Lantern"]
    func named(_ list: UserList, _ start: Int) -> UserList {
      list.copy { value in
        value.entries = list.entries.enumerated().map { index, entry in
          entry.copy { $0.title = titles[(start + index) % titles.count] }
        }
      }
    }
    let own = [named(f.wantToRead, 0), named(f.mine, 2), f.smart, named(done, 4)]
    for theme in [DesignTokens.graphite, DesignTokens.paper] {
      let suffix = theme.id.rawValue
      let state = try ListsScreenState(catalog: f.catalog(own: own, preferences: [f.mine.id: .init(pinnedAtEpochMillis: 1)]),
                                       actions: listsScreenActions())
      let screen = ListsScreen(state: state, contentTopInset: .zero, searchQuery: .constant(""))
      try await capture(screen, "few-\(suffix)", theme: theme)
      try await capture(screen, "columns-\(suffix)", size: CGSize(width: 1080, height: 730), theme: theme)
      #expect(state.columns == 3)
      try await capture(screen.environment(\.phonePreviewScale, DynamicTypeSize.accessibility1.phoneBodyPoints / 17)
        .dynamicTypeSize(.accessibility1), "accessibility-\(suffix)", theme: theme)
      #expect(!state.overlaps)
      let many = (1...200).map { named(f.list("id\($0)", "Reading list \($0)", .User, 3), $0) }
      let middle = try ListsScreenState(catalog: f.catalog(own: many, servers: []), actions: listsScreenActions())
      middle.reportScroll(index: 101, offset: 19)
      try await capture(ListsScreen(state: middle, contentTopInset: .zero, searchQuery: .constant("")),
                        "middle-\(suffix)", theme: theme)
      #expect(middle.route.gridState.firstVisibleItemIndex == 101)
      #expect(middle.route.gridState.firstVisibleItemScrollOffset == 19)
      try middle.setFilter(.Yours)
      try await capture(ListsScreen(state: middle, contentTopInset: .zero, searchQuery: .constant("")),
                        "place-\(suffix)", theme: theme)
      let kinds = try ListsScreenState(catalog: f.catalog(own: own), actions: listsScreenActions())
      try kinds.setFilter(.Server(.KAVITA))
      let kinded = ListsScreen(state: kinds, contentTopInset: .zero, searchQuery: .constant(""))
      try await capture(kinded, "kinds-\(suffix)", theme: theme)
      try await capture(kinded, "kinds-wide-\(suffix)", size: CGSize(width: 1080, height: 730), theme: theme)
    }
  }

  @Test(arguments: [200, 1000]) func onlyTheWindowAsksForArt(count: Int) async throws {
    let f = ListsBrowseTest()
    let catalog = f.catalog(own: (0..<count).map { f.list("id\($0)", "List \($0)", .User, 1) }, servers: [])
    let state = try ListsScreenState(catalog: catalog, actions: listsScreenActions())
    var jackets = Set<String>()
    var palettes = Set<String>()
    let art = ListFolderArt(cover: { item in
      jackets.insert(item.id)
      return libraryListCover(item)
    }, tones: { item, variant in
      #expect(variant == .ShelfRow)
      palettes.insert(item.id)
      return nil
    })
    try await capture(ListsScreen(state: state, contentTopInset: .zero, art: art), "range-\(count)")
    #expect(!jackets.isEmpty && jackets == palettes)
    #expect(jackets.count <= 9)
    #expect(jackets.isSubset(of: Set((0..<9).map { "id\($0):0" })))
  }

  func capture(_ view: some View, _ name: String, size: CGSize = CGSize(width: 393, height: 730),
                       theme: AppTheme = DesignTokens.graphite) async throws {
    let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height, alignment: .top)
      .appTheme(theme).background(theme.colors.background.color))
    let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless,
                          backing: .buffered, defer: false)
    window.contentView = host
    defer { window.orderOut(nil); window.contentView = nil }
    window.orderFront(nil)
    await Task.yield()
    host.layoutSubtreeIfNeeded()
    try await Task.sleep(for: .milliseconds(400))
    host.layoutSubtreeIfNeeded()
    try snapshot(host, name)
  }

  func snapshot(_ host: NSView, _ name: String, directory: String = "loop-lists-overview") throws {
    let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: image)
    let data = try #require(image.representation(using: .png, properties: [:]))
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
      .deletingLastPathComponent().appendingPathComponent(".build").appendingPathComponent(directory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try data.write(to: folder.appendingPathComponent(name + ".png"))
  }
}
#endif
