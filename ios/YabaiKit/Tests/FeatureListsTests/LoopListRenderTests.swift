#if os(macOS)
import AppKit
import CoreModel
import FeatureLibrary
import SwiftUI
import Testing
import YabaiUI

@testable import FeatureLists

/// Mount production editors so their native text fields, scrolling and rules all draw.
@MainActor struct LoopListRenderTests {
  private let fixture = ListsBrowseTest()
  private var titles: [ReadableItem] {
    ["Ochre", "Night Crossing", "Juniper"].map {
      ReadableItem(id: $0, sourceType: .LOCAL, libraryId: "test", title: $0, format: .PDF)
    }
  }

  @Test func manualOrderAndMissingIssue() async throws {
    let list = testList(name: "Voyages", entries: titles.enumerated().map {
      $0.element.toUserListEntry(position: $0.offset, addedAtEpochMillis: 1)
    })
    let books = list.books(ModelStringMap(titles.map { ($0.id, $0) }), ["Ochre": finished()])
    try await showPage(list, books, "manual")
    let available = ModelStringMap(titles.filter { $0.id != "Night Crossing" }.map { ($0.id, $0) })
    let progress = ItemProgressSummary(label: "25%", fraction: 0.25, currentPage: 10, pageCount: 40)
    let partial = list.books(available, ["Ochre": finished(), "Juniper": progress])
    #expect(partial.nextToRead()?.entry.itemId == "Juniper")
    try await showPage(list, partial, "partial")
    try await showPage(testList(name: "Voyages"), [], "blanklist")
    let draft = UserListDraft(
      listId: list.id, name: list.name, description: "A reading order", order: .Custom,
      itemIds: titles.map(\.id))
    let state = UserListEditorState(
      draft: draft, entriesById: [:], itemsById: ModelStringMap(titles.map { ($0.id, $0) }),
      canDelete: true, onDraftChange: { _ in })
    try await mount(UserListEditor(state: state, contentTopInset: 0, onDelete: {}), "edit")
  }

  @Test func builtInAndServerLists() async throws {
    let shared = fixture.collection.copy { $0.server?.isOwned = false }
    #expect(!shared.isEditable)
    let stalled = fixture.emptyStalled.copy { $0.entries = fixture.mine.entries }
    for (name, list) in [
      ("want", fixture.wantToRead), ("stalled", stalled), ("magic", fixture.magic),
      ("serverlist", fixture.readingList), ("shared", shared),
    ] {
      let available = ModelStringMap(list.entries.map { ($0.itemId, $0.asReadableItem()) })
      let reading = ModelStringMap(list.entries.map { ($0.itemId, started(2)) })
      try await showPage(list, list.books(available, reading), name)
    }
  }

  @Test func smartRuleStates() async throws {
    let format = ListRule(field: .Format, operator: .AnyOf, values: ["PDF"])
    let other = ListRule(field: .Format, operator: .AnyOf, values: ["EPUB"])
    let group = ListRuleGroup(matchAll: false, rules: [format, other])
    for (name, rules) in [
      ("smart", ListRules(rules: [format])),
      ("group", ListRules(rules: [format], groups: [group])),
      ("zero", ListRules(rules: [other])),
    ] {
      let state = try SmartListEditorState(
        draft: .init(name: "Voyages", rules: rules),
        items: titles, progressByItemId: [:], onDevice: [], servers: [], canDelete: false,
        onDraftChange: { _ in })
      try await state.evaluateRules()
      #expect(state.matches.count == (name == "zero" ? 0 : titles.count))
      try await mount(SmartListEditor(state: state, contentTopInset: 0, onDelete: {}), name)
    }
  }

  private func showPage(_ list: UserList, _ books: [UserListBook], _ name: String) async throws {
    let state = try UserListPageState(
      list: list, books: books, canSelect: true, allowsBookChanges: { $0.takesBooksByHand },
      onOpenBook: { _ in }, onEdit: {}, onAddBooks: {}, onFilters: { _ in })
    let page = UserListPage(state: state, contentTopInset: 0, onSetOrder: { _ in },
                            onSetHideFinished: { _ in }, onRename: { _, _ in }, onDelete: {})
    try await mount(page, name)
    if name == "manual" {
      state.select([])
      state.tap(try #require(books.first))
      #expect(state.selection?.contains("Ochre") == true)
      try await mount(page, "listpick")
    }
  }

  private func mount<V: View>(_ view: V, _ name: String) async throws {
    let frame = CGRect(x: 0, y: 0, width: 393, height: 852)
    let content = view.frame(width: frame.width, height: frame.height)
      .background(DesignTokens.graphite.colors.background.color)
      .appTheme(DesignTokens.graphite).environment(\._accessibilityReduceMotion, true)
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
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/slice59-renders")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try data.write(to: directory.appendingPathComponent("loop-list-" + name + ".png"))
  }
}
#endif
