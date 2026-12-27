#if os(macOS)
import AppKit
import CoreModel
import FeatureLibrary
import SwiftUI
import Testing
@testable import YabaiUI

@testable import FeatureLists

/// Mount production editors so their native text fields, scrolling and rules all draw.
@MainActor struct LoopListsReviewTests {
  private let fixture = ListsBrowseTest()
  private var titles: [ReadableItem] {
    ["Ochre", "Night Crossing", "Juniper"].map {
      ReadableItem(id: $0, sourceType: .LOCAL, libraryId: "test", title: $0, format: .PDF)
    }
  }

  @Test func emptyManualListHasOneInvitation() throws {
    var taps = 0
    let page = try UserListPageState(list: testList(name: "Voyages"), books: [],
      onOpenBook: { _ in }, onEdit: {}, onAddBooks: { taps += 1 }, onFilters: { _ in })
    #expect(page.headerSummary == "No books yet. Pick titles from your library.")
    #expect(page.coverItems.isEmpty && !page.showsFilters)
    page.firstBooksAction?()
    #expect(taps == 1)
    page.onAddBooks = nil
    #expect(page.firstBooksAction == nil && page.headerSummary == nil)
    #expect(AppLayout.actionMaxWidth == 360)
  }

  @Test func tileNamesCanWrapAtAccessibilitySizes() {
    #expect(ListTile.nameLines(.large) == 1)
    #expect(ListTile.nameLines(.accessibility1) == 2)
  }

  @Test func addBooksSelection() async throws {
    var input = LibraryScreenInput(source: .LOCAL, browseContextKey: "list", items: titles)
    let foldPage = LibraryFoldPage()
    foldPage.update(items: titles, progressByItemId: [:])
    input.foldPage = foldPage
    input.addingToList = "Voyages"
    input.selectAnyItem = true
    input.gridCellSizeDp = 140
    input.sortMode = .TITLE
    let screen = LibraryScreenState(input: input, callbacks: .init())
    screen.restoreSelection(["Ochre"])
    screen.tap(try #require(titles.last))
    #expect(screen.selectedIds.count == 2)
    // The Done bar lives in YabaiApp. This mounts the production Library controls and grid.
    var slots = LibraryScreenSlots()
    slots.foldTools = { state, pane in
      AnyView(LibraryFoldTools(state: state, pane: pane, downloads: AnyView(EmptyView())) { EmptyView() })
    }
    try await mount(LibraryScreen(state: screen, slots: slots), "add")
    #expect(foldPage.fold.held && screen.selectedIds.count == 2)
  }

  @Test func aListCanFoldAndOpenWithItsOwnHeadingAndRows() async throws {
    let books = (1...12).map { number in
      ReadableItem(id: String(number), sourceType: .LOCAL, libraryId: "test",
                   title: "Voyage \(number)", format: .PDF)
    }
    let page = LibraryFoldPage()
    let progress = ItemProgressSummary(label: "Half", fraction: 0.5, lastReadAtEpochMillis: 100)
    page.update(items: books, progressByItemId: ["1": progress])
    page.measure(size: CGSize(width: 393, height: 852), statusBar: 0, fontScale: 1)
    page.fold.reduceMotion = true
    #expect(page.books.map(\.item) == books && page.books.allSatisfy { $0.entry.series == nil })
    #expect(page.front?.progress == progress && page.words.first?.action == "Continue")
    let art = LibraryPileArt()
    let touch = LibraryPileTouch()
    var measured: CGFloat = 0
    var sawRow = false
    let content = ZStack(alignment: .top) {
      LibraryPileLayer(page: page, touch: touch, art: art)
      VStack(spacing: 0) {
        LibraryFoldBar(page: page)
        FoldList(page: page, art: art, touch: touch, range: page.fold.range,
                 headingHeight: Binding(get: { measured }, set: { measured = $0 }),
                 height: 852 - libraryFoldBar, bottom: 0) {
          Text("Voyages")
        } rows: {
          VStack {
            ForEach(books, id: \.id) { book in
              Text(book.title).frame(height: 72).onAppear { sawRow = true }
            }
          }
        }
      }
    }
    try await mount(content, "voyages") {
      #expect(measured > 0 && sawRow && !page.fold.isUp)
      page.fold.bringUp()
      for _ in 0..<200 {
        if abs(page.fold.offset - page.fold.range) < 1 { break }
        try await Task.sleep(for: .milliseconds(10))
      }
      #expect(page.fold.isUp && abs(page.fold.offset - page.fold.range) < 1)
      page.fold.open()
      for _ in 0..<200 {
        if abs(page.fold.offset) < 1 { break }
        try await Task.sleep(for: .milliseconds(10))
      }
      #expect(!page.fold.isUp && abs(page.fold.offset) < 1)
    }
  }

  @Test func shelfFailureLeavesDraftVisible() async throws {
    let draft = UserListDraft(
      listId: "shelf", name: "Book club", description: "", order: .DateAdded,
      itemIds: titles.map(\.id), kind: .ServerShelf)
    let state = UserListEditorState(
      draft: draft, entriesById: [:], itemsById: ModelStringMap(titles.map { ($0.id, $0) }),
      canDelete: true, orders: [.DateAdded, .Title], serverName: "Grimmory",
      onDraftChange: { _ in })
    let toasts = AppToastState()
    let message = shelfChangeFailedMessage(sourceName: "Grimmory", error: URLError(.notConnectedToInternet))
    toasts.show(AppToastMessage(text: message, icon: .error))
    try await mount(UserListEditor(state: state, contentTopInset: 0, onDelete: {})
      .safeAreaInset(edge: .bottom, spacing: .zero) {
        UserListSaveAction(state: state, onSave: {}).reserveToastClearance()
      }
      .overlayPreferenceValue(LoopDockHeight.self) { height in
        AppToastHost(
          state: toasts, bottomPadding: AppToastDefaults.bottomPadding + height, aboveNavigationBar: false)
      }, "shelferror")
    #expect(state.draft == draft)
  }

  @Test func manualListSheets() async throws {
    let list = testList(name: "Voyages")
    try await mount(AppSheetLayout(title: "List order", height: .content) {
      UserListOrderChoices(list: list, onSetOrder: { _ in }, onSetHideFinished: { _ in })
    } primaryAction: { LoopDoneButton {} }.environment(\.loopSheet, true), "listSort")
    let draft = UserListDraft(
      listId: list.id, name: list.name, description: "A reading order", order: .Custom,
      itemIds: titles.map(\.id))
    let state = UserListEditorState(
      draft: draft, entriesById: [:], itemsById: ModelStringMap(titles.map { ($0.id, $0) }),
      canDelete: true, onDraftChange: { _ in })
    let editor = UserListEditor(state: state, contentTopInset: 0, onDelete: {})
    let row = try #require(state.rows.dropFirst().first)
    try await mount(AppSheetLayout(title: row.title, subtitle: "Book 2 of 3", height: .content) {
      editor.moveChoices(row)
    }.environment(\.loopSheet, true), "move")
    state.requestDelete()
    #expect(state.confirmDelete)
    try await mount(editor.deletion, "delete")
  }

  @Test func serverListsAndCreate() async throws {
    let catalog = fixture.catalog()
    let state = try ListsScreenState(catalog: catalog, actions: listsScreenActions())
    let tile = try #require(state.presentations[fixture.mine.id])
    try await mount(AppSheetLayout(title: "List actions", height: .content) {
      ListActionChoices(presentation: tile, cover: libraryListCover, menu: state.menu(fixture.mine)) {}
    }.environment(\.loopSheet, true), "manage")
    let filter = ListsFilter.Server(.GRIMMORY)
    try state.setFilter(filter)
    try await mount(ListsScreen(state: state, contentTopInset: .zero), "placeLists")
    let page = catalog.placePage(filter, ListsChoices().placeChoice(filter))
    try await mount(AppSheetLayout(title: "Sort lists", height: .content) {
      ListsPlaceSortOptions(page: page, change: { _ in })
    }.environment(\.loopSheet, true), "placeSort")
    let dialog = NewListDialogState(servers: [.shelf(.GRIMMORY)])
    dialog.name = "Voyages"
    try await mount(AppSheetLayout(title: "New list", height: .content) {
      NewListForm(state: dialog)
    } primaryAction: {
      LoopPrimaryAction("Create list", icon: .Add, enabled: dialog.canCreate) {}
    }, "create")
  }

  @Test func smartChoices() async throws {
    try await mount(AppSheetLayout(title: "Sort by", height: .content) {
      ListEditorChoice(
        title: "Sort by", options: [UserListOrder.DateAdded, .Title, .Published],
        selected: .DateAdded, label: { $0.sortLabel() }, onSelected: { _ in }).choices
    }.environment(\.loopSheet, true), "smartOrder")
    try await mount(AppSheetLayout(title: "Limit", height: .content) {
      ListEditorChoice(
        title: "Limit", options: SmartListLimits, selected: nil,
        label: { $0.map(String.init) ?? "Every match" },
        onSelected: { _ in }).choices
    }.environment(\.loopSheet, true), "limit")
    try await mount(AppSheetLayout(title: "Add rule", height: .halfToFull) {
      ListRulePickerSheetContent(onServer: nil, showShelf: false, onPick: { _ in })
    }.environment(\.loopSheet, true), "changeRule")
    let value = ListRuleValueState(
      field: .Format, initial: ListRule(field: .Format, operator: .AnyOf, values: ["PDF"]),
      pool: titles, context: listRuleContext([:], [], nowEpochMillis: 1), shelfNames: [])
    try await mount(AppSheetLayout(title: "Format", height: .content) {
      ListRuleValueSheetContent(state: value)
    } primaryAction: {
      ListRuleValueSheetFooter(state: value, onSave: {})
    }.environment(\.loopSheet, true), "rule")
  }

  @Test func savedFilters() async throws {
    let picks = SmartListFilter(sourceType: .LOCAL, filters: LibraryFilterState(formats: [.PDF]))
    let spec = SmartListSpec(rules: picks.filters.toListRules(picks.sourceType), filter: picks)
    let list = testList(name: "Voyages", kind: .Smart, entries: titles.enumerated().map {
      $0.element.toUserListEntry(position: $0.offset, addedAtEpochMillis: 1)
    }).copy {
      $0.order = .DateAdded
      $0.smart = spec
    }
    let books = list.books(ModelStringMap(titles.map { ($0.id, $0) }), [:])
    let state = try UserListPageState(
      list: list, books: books, onOpenBook: { _ in }, onEdit: {}, onFilters: { _ in })
    let page = UserListPage(
      state: state, contentTopInset: 0, onSetOrder: { _ in },
      onSetHideFinished: { _ in }, onRename: { _, _ in }, onDelete: {})
    #expect(page.filtersChip?.badgeCount == 1)
    try await mount(page, "saved")
  }

  private func mount<V: View>(_ view: V, _ name: String, check: () async throws -> Void = {}) async throws {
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
    try await check()
    let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: image)
    let data = try #require(image.representation(using: .png, properties: [:]))
    #expect(image.pixelsWide >= 393 && image.pixelsHigh >= 852)
    let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/review60-lists")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try data.write(to: directory.appendingPathComponent(name + ".png"))
  }
}
#endif
