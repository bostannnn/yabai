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
    try await capture(ListsSearchResults(state: state, contentTopInset: .zero), "listsearch")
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

  @Test func gridRespondsToWidthAndSavedSize() async throws {
    let state = try ListsScreenState(catalog: ListsBrowseTest().catalog(), actions: listsScreenActions())
    let small = ListsScreen(state: state, contentTopInset: .zero, cellSizeDp: LibraryCoverSize.Small.cellSizeDp)
    try await capture(small, "lists-compact")
    let compact = state.columns
    let size = CGSize(width: 1080, height: 730)
    try await capture(small, "lists-wide", size: size)
    let wide = state.columns
    #expect(wide > compact)
    let large = ListsScreen(state: state, contentTopInset: .zero, cellSizeDp: LibraryCoverSize.Large.cellSizeDp)
    try await capture(large, "lists-wide-large", size: size)
    #expect(state.columns < wide && state.columns > compact)
    let revision = state.revision
    try state.resizeGrid(columns: state.columns)
    #expect(revision == state.revision)
  }

  private func capture(_ view: some View, _ name: String, size: CGSize = CGSize(width: 393, height: 730)) async throws {
    let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height, alignment: .top)
      .appTheme(DesignTokens.graphite).background(DesignTokens.graphite.colors.background.color))
    let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless,
                          backing: .buffered, defer: false)
    window.contentView = host
    defer { window.orderOut(nil); window.contentView = nil }
    window.orderFront(nil)
    await Task.yield()
    host.layoutSubtreeIfNeeded()
    try await Task.sleep(for: .milliseconds(400))
    host.layoutSubtreeIfNeeded()
    let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: image)
    let data = try #require(image.representation(using: .png, properties: [:]))
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
      .deletingLastPathComponent().appendingPathComponent(".build/loop-lists-overview")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try data.write(to: folder.appendingPathComponent(name + ".png"))
  }
}
#endif
