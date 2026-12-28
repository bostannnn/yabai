import CoreModel
import FeatureReaderPreferences
import Foundation
import ImageIO
import SwiftUI
import Synchronization
import Testing
import UniformTypeIdentifiers
import YabaiUI

@testable import FeatureLibrary

@MainActor struct LibraryScreensAddedTests {
  @Test func added_menu_order_for_book_series_downloaded_imported_and_not_downloadable() {
    let book = screenItem(format: .EPUB)
    let context = LibraryItemActionContext(downloadableItemIds: [book.id], onAddToList: { _ in })
    #expect(
      libraryItemMenuEntries(
        item: book, context: context, canSelect: true, canDeleteImported: false
      ).map(\.action) == [.bookPage, .download, .addToList, .markRead(true), .select])
    let entries = libraryItemMenuEntries(
      item: book, context: context, canSelect: true, canDeleteImported: false)
    #expect(
      entries.map(\.title) == ["Book page", "Download", "Add to list", "Mark finished", "Select"])
    #expect(entries.last?.dividerBefore == true)
    let downloaded = LibraryItemActionContext(
      progressByItemId: [book.id: .init(label: "Finished", fraction: 1, isFinished: true)],
      deletableDownloadedItemIds: [book.id], onAddToList: { _ in })
    #expect(
      libraryItemMenuEntries(
        item: book, context: downloaded, canSelect: false, canDeleteImported: false
      ).map(\.action) == [.bookPage, .deleteDownload, .addToList, .markRead(false)])
    var local = screenItem(source: .LOCAL, format: .EPUB)
    local.isLocalImport = true
    #expect(
      libraryItemMenuEntries(
        item: local, context: .init(), canSelect: false, canDeleteImported: true
      ).map(\.action) == [.bookPage, .markRead(true), .deleteImported])
    #expect(
      libraryItemMenuEntries(
        item: book, context: .init(), canSelect: false, canDeleteImported: false
      ).map(\.action) == [.bookPage, .markRead(true)])
    let series = ReadableItem(
      id: "kavita:series:1", sourceType: .KAVITA, libraryId: "library", title: "Akira",
      format: .CBZ, issueCount: 22)
    let seriesContext = LibraryItemActionContext(
      downloadableItemIds: [series.id], seriesReadingDirectionFor: { _ in .ltr },
      seriesReaderModeFor: { _ in .paged }, onAddToList: { _ in })
    let actions = libraryItemMenuEntries(
      item: series, context: seriesContext, canSelect: true, canDeleteImported: false
    ).map(\.action)
    #expect(actions.first == .bookPage)
    #expect(actions.last == .select)
    #expect(actions.contains(.download))
    #expect(actions.contains(.direction(.ltr)))
    #expect(actions.contains(.readerMode(.paged)))
  }
  @Test func selectAllUsesOneWindowAndHashedCardMembership() throws {
    let books = (0..<5_000).map { screenItem(String($0)) }
    let ids = books.map(\.id)
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "large", items: books)
    input.actionContext.downloadableItemIds = ModelStringSet(ids)
    let state = LibraryScreenState(input: input)
    state.startSelection()
    state.selectAll()
    #expect(state.selectedIds == ids)
    // ModelStringSet uses a dictionary keyed by literal UTF-16. One probe per card.
    let picked: ModelStringSet = state.selectedIdSet
    #expect(picked.count == 5_000)
    #expect(ids.allSatisfy(picked.contains))
    let last = try #require(books.last)
    func lastPicked() -> Bool? {
      LibraryGridCellModel(item: last, state: state, context: state.effectiveContext).selection
    }
    #expect(lastPicked() == true)
    state.tap(last)
    #expect(lastPicked() == false)
    state.tap(last)
    #expect(state.selectedIds == ids)
    #expect(state.selectionComputations == 1)
    input.actionContext.downloadingItemIds = [last.id]
    state.update(input)
    state.tap(last)
    #expect(lastPicked() == false)
    #expect(state.selectionComputations == 2)
    state.closeSelection()
    #expect(state.selectedIdSet.isEmpty)
  }

  @Test func added_selection_start_toggle_select_all_bottom_bar_and_each_action_ends_it() {
    let a = screenItem("1")
    let b = screenItem("2")
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "selection", items: [a, b])
    input.actionContext.downloadableItemIds = [a.id, b.id]
    var callbacks = LibraryScreenCallbacks()
    var downloads: [String] = []
    var lists: [String] = []
    var marked: [String] = []
    var toast = ""
    callbacks.onDownloadSelection = { downloads = $0 }
    callbacks.onAddSelectionToList = { lists = $0 }
    callbacks.onMarkSelectionRead = { ids, _ in marked = ids }
    callbacks.onToast = { toast = $0 }
    let state = LibraryScreenState(input: input, callbacks: callbacks)
    state.perform(.select, item: b)
    #expect(state.selectedIds == [b.id])
    #expect(state.hideTabBar)
    state.tap(a)
    #expect(state.selectedIds == [a.id, b.id])
    state.tap(b)
    #expect(state.selectedIds == [a.id])
    state.performSelection(.download)
    #expect(downloads == [a.id])
    #expect(!state.hideTabBar && state.selectedIds.isEmpty)
    state.startSelection()
    #expect(state.selectedIds.isEmpty && state.hideTabBar)
    state.selectAll()
    #expect(state.selectedIds == [a.id, b.id])
    state.performSelection(.addToList)
    #expect(lists == [a.id, b.id])
    #expect(!state.selectionMode)
    for read in [true, false] {
      state.startSelection(item: b)
      state.performSelection(.markRead(read))
      #expect(marked == [b.id])
      #expect(!state.selectionMode)
      #expect(toast == "Marked as \(read ? "finished" : "unread")")
    }
  }
  @Test func added_pull_to_refresh_only_server_and_waits_until_refresh_ends() async {
    let called = Mutex(0)
    let state = LibraryRefreshState()
    let action = LibraryRefreshAction(enabled: true, refreshing: false) {
      called.withLock { $0 += 1 }
    }
    state.update(source: .LOCAL, action: action)
    #expect(!state.canPullToRefresh)
    await state.pull()
    #expect(called.withLock { $0 } == 0)
    state.update(source: .KAVITA, action: action)
    #expect(state.canPullToRefresh)
    var completed = false
    let task = Task {
      await state.pull()
      completed = true
    }
    for _ in 0..<100 {
      if called.withLock({ $0 }) == 1 { break }
      await Task.yield()
    }
    #expect(called.withLock { $0 } == 1)
    #expect(!completed)
    state.update(source: .KAVITA, action: .init(enabled: true, refreshing: true, onRefresh: {}))
    #expect(!completed)
    state.update(source: .KAVITA, action: action)
    await task.value
    #expect(completed)
  }
  @Test func added_rail_three_sorts_only_large_grid_at_393_and_pages_metadata() throws {
    let book = screenItem(title: "Batman", format: .EPUB)
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "rail", items: [book])
    for sort in LibrarySortMode.allCases {
      input.sortMode = sort
      #expect(
        LibraryScreenState(input: input).railVisible == [.TITLE, .AUTHOR, .SERIES].contains(sort))
    }
    let columns = try libraryGridColumns(
      availableWidth: 393 - Float(AppLayout.gutter * 2),
      metrics: .init(cellSizeDp: input.gridCellSizeDp), pixelsPerPoint: 3)
    #expect(columns.count == 2)
    #expect(input.gridCellSizeDp == 176)
    input.sortMode = .PAGES
    input.pageCounts = [book.id: 212]
    #expect(LibraryGridCoverCard(item: book, state: .init(input: input)).metaLabel == "212 pages")
  }
  /// A short title and a long one take the same room, so the counts below them stand at one height.
  @Test(arguments: [LibraryCoverSize.Small, .Medium, .Large, .Huge])
  func added_titles_have_the_room_of_two_lines_at_every_cover_size(size: LibraryCoverSize) throws {
    let book = screenItem(title: "Akira", format: .EPUB)
    func height(_ title: String, scale: CGFloat) throws -> Int {
      let card = LibraryCoverActionCard(
        item: book, title: title, coverImageUrlProvider: { _, _ in nil }, trailingText: "212 pages",
        reserveTrailingLine: true, gridSize: size, onClick: {})
      let picture = ImageRenderer(content: card.frame(width: CGFloat(size.cellSizeDp))
        .environment(\.phonePreviewScale, scale))
      picture.scale = 2
      return try #require(picture.cgImage).height
    }
    let long = "The Lantern Keepers of the Northern Harbour and Other Stories"
    for scale in [1, 1.3] as [CGFloat] {
      #expect(try height("Akira", scale: scale) == height(long, scale: scale), "text at \(scale)")
    }
  }
  @Test func added_book_comic_pile_empty_state_render_smokes() throws {
    let book = screenItem(title: "The Lantern Keepers", format: .EPUB)
    let comic = screenItem(title: "Akira", issues: 22)
    let tile = ImageRenderer(
      content: LibraryCoverActionCard(
        item: book, title: book.title, coverImageUrlProvider: { _, _ in nil }, onClick: {}
      ).frame(width: 109))
    #expect(try #require(tile.cgImage).width == 109)
    try saveRender(tile.cgImage, "book-tile")
    let pile = ImageRenderer(
      content: LibraryCoverActionCard(
        item: comic, title: comic.title, coverImageUrlProvider: { _, _ in nil }, coverPile: true,
        onClick: {}
      ).frame(width: 109))
    #expect(try #require(pile.cgImage).width == 109)
    try saveRender(pile.cgImage, "comic-pile")
    let empty = ImageRenderer(content: LibraryEmptyState(source: .LOCAL).frame(width: 393))
    #expect(try #require(empty.cgImage).height > 118)
    try saveRender(empty.cgImage, "empty-state")
  }
}

@MainActor private func saveRender(_ value: CGImage?, _ name: String) throws {
  let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().appendingPathComponent(".build/slice54-renders")
  try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
  let image = try #require(value)
  let destination = try #require(
    CGImageDestinationCreateWithURL(
      root.appendingPathComponent(name + ".png") as CFURL, UTType.png.identifier as CFString, 1, nil
    ))
  CGImageDestinationAddImage(destination, image, nil)
  #expect(CGImageDestinationFinalize(destination))
}
