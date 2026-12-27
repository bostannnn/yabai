import CoreModel
import FeatureLibrary
import Foundation
import Testing
import YabaiUI

@testable import FeatureLists

@MainActor struct ListsPageAndSheetsAddedTest {
  func page(_ list: UserList, _ books: [UserListBook] = []) throws -> UserListPageState {
    try .init(
      list: list, books: books, canSelect: true, onOpenBook: { _ in }, onEdit: {}, onAddBooks: {},
      onFilters: { _ in })
  }
  @Test(arguments: UserListKind.allCases) func addedHeaderAndEmptyStatePerKind(kind: UserListKind)
    throws
  {
    var list = testList(kind: kind)
    if [.ServerShelf, .ServerReadingList, .ServerCollection, .ServerMagicShelf].contains(kind) {
      list.server = .init(
        sourceType: kind == .ServerCollection || kind == .ServerReadingList ? .KAVITA : .GRIMMORY,
        remoteId: "1", isOwned: true)
    }
    let state = try page(list)
    let captions: [UserListKind: String] = [
      .User: "Your list · on this device", .WantToRead: "Built in · on this device",
      .Finished: "Updates itself · every source",
      .Stalled: "Updates itself · every source", .Smart: "Smart list · updates itself",
      .ServerShelf: "Grimmory shelf · on the server",
      .ServerMagicShelf: "Grimmory magic shelf · updates itself",
      .ServerCollection: "Kavita collection · on the server",
      .ServerReadingList: "Kavita reading list · on the server",
    ]
    #expect(state.caption == captions[kind])
    #expect(state.summary == (kind == .ServerCollection ? "0 series" : kind == .Finished ? "" : "No books yet"))
    #expect(state.emptyTitle == "No books yet")
    if kind == .Smart {
      #expect(state.emptyLine == "Nothing in your library matches these filters now.")
    }
    if kind == .Finished { #expect(state.emptyLine == "A book you finish lands here by itself.") }
    if kind == .Stalled { #expect(state.emptyLine.contains("three weeks")) }
    if kind == .ServerCollection {
      #expect(state.emptyLine == "Nothing in this collection that your library holds.")
    }
  }
  @Test func aFilterDropsHiddenPicksAndSelectAllTakesOnlyRemainingBooks() throws {
    let items = ["a", "b", "c"].map { id in
      ReadableItem(id: id, sourceType: .LOCAL, libraryId: "test", title: id, format: id == "a" ? .PDF : .EPUB)
    }
    let list = testList(entries: items.enumerated().map {
      $0.element.toUserListEntry(position: $0.offset, addedAtEpochMillis: 1)
    })
    let state = try page(list, list.books(ModelStringMap(items.map { ($0.id, $0) }), [:]))
    #expect(state.headingCount == "3")
    try state.setNarrowing(.init(libraries: ["test"]))
    #expect(state.headingCount == "3 of 3")
    state.select(["a", "b"])
    try state.setNarrowing(.init(formats: [.EPUB]))
    #expect(state.selection == ["b"] && state.canSelectAll)
    state.selectAll()
    #expect(state.selection == ["b", "c"] && !state.canSelectAll)
    #expect(state.headingCount == "2 of 3")
    try state.setNarrowing(.init(formats: [.CBZ]))
    #expect(state.selection == nil && !state.canSelect && !state.canSelectAll)
  }

  @Test func hideFinishedExcludesFinishedBooksAndKeepsTotalEvenWhenNoneRemain() throws {
    var list = testList(entries: [entry("a", 0), entry("b", 1), entry("c", 2)])
    let catalog = items("a", "b", "c")
    let state = try page(list, list.books(catalog, [:]))
    state.selectAll()
    list.hideFinished = true
    try state.update(list: list, books: list.books(catalog, ["a": finished(), "b": finished()]))
    #expect(state.headingCount == "1 of 3" && state.narrowing.isEmpty)
    #expect(state.selection == ["c"] && !state.canSelectAll)
    state.selectAll()
    #expect(state.selection == ["c"])
    try state.update(list: list, books: list.books(catalog, ["a": finished(), "b": finished(), "c": finished()]))
    #expect(state.headingCount == "0 of 3" && state.selection == nil)
  }

  @Test func addedNumberNextMissingFinishedAndHideFinished() throws {
    let list = testList(entries: [entry("a", 0), entry("b", 1), entry("c", 2)])
    let books = list.books(items("a", "b"), ["a": finished()])
    let state = try page(list, books)
    #expect(state.shown.map(\.number) == [1, 2, 3])
    #expect(state.shown[0].book.isFinished)
    #expect(state.shown[1].line.hasPrefix("Next · "))
    #expect(state.shown[2].line == "Not in your library")
    #expect(state.shown[2].book.isMissing)
    let missingMenu = state.bookMenu(state.shown[2].book, context: nil, onDeleteImported: nil)
    #expect(missingMenu.map(\.title) == ["Select"])
    missingMenu.first?.action()
    #expect(state.selection == ["c"])
    state.select(nil)
    try state.update(list: list.copy { $0.hideFinished = true }, books: books)
    #expect(state.shown.map(\.number) == [2, 3])
    try state.update(list: list.copy { $0.order = .Title }, books: books)
    #expect(state.shown.allSatisfy { $0.number == nil && !$0.isNext })
    let allRead = books.map { $0.copy { $0.progress = finished() } }
    try state.update(list: list.copy { $0.hideFinished = true }, books: allRead)
    #expect(state.shown.isEmpty)
    #expect(state.emptyTitle == "Every book here is finished")
  }
  @Test(arguments: UserListKind.allCases) func addedPageMenusPerKind(kind: UserListKind) throws {
    var list = testList(kind: kind)
    if kind == .Smart { list.smart = .init(rules: ListRules()) }
    if [.ServerShelf, .ServerReadingList, .ServerCollection, .ServerMagicShelf].contains(kind) {
      list.server = .init(sourceType: .KAVITA, remoteId: "1", isOwned: true)
    }
    let state = try page(list)
    let menu = state.menu(preference: .init(), onPin: { _ in }, onHide: { _ in })
    #expect(menu.contains { $0.id == "rename" } == (list.isEditable && kind != .WantToRead))
    #expect(
      menu.contains { $0.id == "delete" }
        == (list.isEditable && (kind == .User || kind == .Smart || list.server != nil)))
    #expect(menu.first?.id == (kind == .Smart ? "filters" : "add"))
    if let delete = menu.first(where: { $0.id == "delete" }) {
      #expect(delete.destructive)
      delete.action()
      #expect(state.deleteOpen)
    }
  }
  @Test func addedRenameAndPageSelection() throws {
    let list = testList(entries: [entry("a", 0), entry("b", 1)])
    let state = try page(list, list.books([:], [:]))
    state.startRename()
    state.renameName = "  New name  "
    state.renameDescription = "  Note  "
    var result: [String] = []
    state.rename { result = [$0, $1] }
    #expect(result == ["New name", "Note"])
    #expect(!state.renameOpen)
    state.selectAll()
    #expect(state.selection == ["a", "b"])
  }
  @Test func addedManualEditorMoveRemoveDragAndDelete() throws {
    var changed: UserListDraft?
    let draft = UserListDraft(
      listId: "one", name: "Before", description: "", order: .Title, itemIds: ["a", "b", "c"])
    let state = UserListEditorState(
      draft: draft, entriesById: [:], itemsById: items("a", "b", "c"), canDelete: true
    ) { changed = $0 }
    state.rename("After")
    #expect(changed?.name == "After")
    #expect(state.menu(index: 1).map(\.title) == ["Move up", "Move to the top", "Move down"])
    state.move(from: 2, to: 0)
    #expect(state.draft.itemIds == ["c", "a", "b"])
    #expect(state.draft.order == .Custom)
    state.move(from: 0, to: 1)
    #expect(state.draft.itemIds == ["a", "c", "b"])
    state.reorder.updateBounds(index: 0, top: 0, height: 64)
    state.reorder.updateBounds(index: 1, top: 64, height: 64)
    state.reorder.onDragStart(index: 0)
    state.reorder.onDrag(deltaY: 70)
    state.reorder.onDragEnd()
    #expect(state.draft.itemIds == ["c", "a", "b"])
    state.remove("a")
    #expect(state.draft.itemIds == ["c", "b"])
    #expect(state.draft.removedItemIds.contains("a"))
    var deleted = false
    state.requestDelete()
    #expect(state.confirmDelete)
    state.delete { deleted = true }
    #expect(deleted && !state.confirmDelete)
    let saved = try JSONDecoder().decode(
      UserListEditorState.Snapshot.self, from: JSONEncoder().encode(state.save()))
    #expect(UserListEditorState.restoreDraft(saved) == state.draft)
    state.rename("  ")
    #expect(!state.canSave)
  }
  @Test func addedAddToListTicksNumberAndServerContract() throws {
    let list = testList(entries: (0..<14).map { entry("\($0)", $0) })
    let server = list.copy {
      $0.id = "server"
      $0.kind = .ServerReadingList
      $0.server = .init(sourceType: .KAVITA, remoteId: "one", isOwned: true)
    }
    let state = AddToListState(items: [listBook("6")], lists: [list], serverLists: [server])
    let row = try #require(state.sections.first?.rows.first)
    #expect(row.checked)
    #expect(list.checkRowLine([listBook("6")]) == "Number 7 of 14")
    #expect(row.line == "Your lists · Number 7 of 14")
    #expect(state.sections.last?.rows.first?.line == "Kavita · Number 7 of 14")
    #expect(row.covers.map(\.id) == ["0", "1", "2", "3"])
    #expect(state.sections.count == 2)
    var tick: Bool?
    state.toggle(row) { _, value in tick = value }
    #expect(tick == false)
    #expect(row.checked)
    state.update(items: [listBook("6"), listBook("absent")], lists: [list], serverLists: [server])
    #expect(state.sections.first?.rows.first?.checked == false)
    #expect(state.sections.first?.rows.first?.line == "Your lists · 14 books")
    state.update(
      items: [listBook("6"), listBook("7", source: .GRIMMORY)], lists: [list], serverLists: [server]
    )
    #expect(state.sections.count == 1)
    state.update(items: [listBook("6"), listBook("7")], lists: [list], serverLists: [server])
    #expect(state.sections.first?.rows.first?.checked == true)
  }
  @Test func membershipDestinationsFollowConfirmedUpdates() throws {
    let list = testList()
    let book = listBook("a")
    let state = AddToListState(items: [book], lists: [list])
    let row = try #require(state.sections.first?.rows.first)
    #expect(row.line == "Your lists")
    state.toggle(row) { _, adding in #expect(adding) }
    #expect(state.sections.first?.rows.first?.checked == false)
    state.update(items: [book], lists: [testList(entries: [entry("a", 0)])])
    #expect(state.sections.first?.rows.first?.line == "Your lists · Number 1 of 1")
    #expect(state.sections.first?.rows.first?.checked == true)
    state.update(items: [book], lists: [testList(kind: .WantToRead)], wantToReadNote: "Also on Kavita")
    #expect(state.sections.first?.rows.first?.line == "Your lists · Also on Kavita")
  }
  @Test func addedNewListKeepItFocusEmptyNameAndSnapshot() throws {
    let state = NewListDialogState(servers: [.readingList(.KAVITA), .shelf(.GRIMMORY)])
    #expect(!state.canCreate)
    state.appear()
    #expect(state.focusName)
    #expect(
      state.servers.map(\.description) == [
        "A reading list, also in Kavita's web reader. Kavita issues only.",
        "A shelf, also in Grimmory's web app. Grimmory books only.",
      ])
    state.name = "  Books  "
    state.chosen = "Kavita"
    var result = ""
    state.create { name, server in result = name + ":" + (server?.name ?? "device") }
    #expect(result == "Books:Kavita")
    let saved = try JSONDecoder().decode(
      NewListDialogState.Snapshot.self, from: JSONEncoder().encode(state.save()))
    #expect(NewListDialogState(servers: state.servers, saved: saved).server?.sourceType == .KAVITA)
    state.update(servers: [])
    #expect(state.server == nil)
    #expect(!state.canCreate)
    state.chosen = nil
    #expect(state.canCreate)
  }
  @Test func addedWhatShowsSwitchesFinishedAndFirstFive() throws {
    let fixture = ListsBrowseTest()
    let hidden = (0..<7).map { testList("hidden:\($0)") }
    let other = fixture.shelf.copy { $0.server?.isOwned = false }
    let catalog = fixture.catalog(
      own: hidden, servers: [other, fixture.collection, fixture.magic.copy { $0.entries = [] }],
      preferences: ModelStringMap(hidden.map { ($0.id, ListPreference(hidden: true)) }))
    let state = WhatListsShowsState(catalog: catalog)
    #expect(state.named.count == 5 && state.canSeeAll)
    state.seeAll()
    #expect(state.named.count == 7 && !state.canSeeAll)
    let rows = state.sections.flatMap(\.rows)
    let others = try #require(rows.first { $0.id == .others(.GRIMMORY) })
    var changed = ListsShowing()
    state.change(others) { changed = $0 }
    #expect(changed.hideOthers.contains(.GRIMMORY))
    let collections = try #require(rows.first { $0.id == .collections })
    state.change(collections) { changed = $0 }
    #expect(changed.hideCollections)
    let empty = try #require(rows.first { $0.id == .empty(.GRIMMORY) })
    state.change(empty) { changed = $0 }
    #expect(changed.hideEmpty.contains(.GRIMMORY))
    for mode in ListsFinished.allCases {
      state.finish(mode) { changed = $0 }
      #expect(changed.finished == mode)
    }
  }
}

extension ListsPageAndSheetsAddedTest {
  @Test func missingListCheckProtectsAReplacementAndUnrelatedDrafts() {
    let list = ListsBrowseTest().magic
    let route = ListsRouteState(openListId: list.id, filter: .Yours)
    route.openListSnapshot = list
    route.smartDraft = SmartListDraft(listId: list.id)
    route.closeMissingList(textKey(list.id))
    #expect(route.isEditing && route.openListId == list.id)
    route.openListSnapshot = nil
    route.closeMissingList(textKey("other"))
    #expect(route.isEditing && route.openListId == list.id)
    route.closeMissingList(textKey(list.id))
    #expect(!route.isEditing && route.openListId == nil && route.filter == .Yours)
    route.openList(list.id)
    route.smartDraft = SmartListDraft(listId: "other")
    route.closeMissingList(textKey(list.id))
    #expect(route.smartDraft?.listId == "other" && route.openListId == nil)
  }

  @Test func emptySelectionEndsWhenTheLastBookDisappearsAndStaleActionsCannotRestartIt() throws {
    let list = testList(entries: [entry("a", 0)])
    let state = try page(list, list.books(items("a"), [:]))
    var routeSelection: ModelStringSet?
    state.onSelectionChange = { routeSelection = $0 }
    func selectAction() -> AppContextAction? {
      state.menu(preference: .init(), onPin: { _ in }, onHide: { _ in }).first { $0.id == "select" }
    }
    let select = try #require(selectAction())
    select.action()
    #expect(state.selection == [] && routeSelection == [])
    try state.update(list: list, books: [])
    #expect(!state.canSelect && selectAction() == nil)
    select.action()
    #expect(state.selection == nil && routeSelection == nil)
    try state.update(list: list, books: list.books(items("a"), [:]))
    #expect(state.canSelect && selectAction() != nil && state.selection == nil)
  }
}
