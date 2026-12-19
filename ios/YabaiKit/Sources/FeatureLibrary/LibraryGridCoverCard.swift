import CoreModel
import SwiftUI
import YabaiUI

/// Center the full-size target on the existing glyph. Its outside half fits
/// inside the grid spacing, while the metadata leaves its inside half clear.
enum LibraryGridActionLayout {
  static let offset = min(AppLayout.gridGap, (AppLayout.iconTouchSize - AppLayout.smallIcon) / 2)
  static let reservedWidth = AppLayout.iconTouchSize - offset
}

/// The jacket also draws a generated placeholder while the image loads. Keep its
/// inputs in the comparison, even when the title below the cover is hidden.
struct LibraryGridCellModel: Equatable {
  let id: String
  let title: String
  let metaLabel: String?
  let coverURL: String?
  let variant: LibraryCoverImageVariant
  private let placeholder: JacketInputs
  let comic: Bool
  let series: Bool
  let downloaded: Bool
  let read: Bool
  let fadeRead: Bool
  let size: LibraryCoverSize
  var showTitle: Bool { size.showsTitle }
  let progress: Float?
  let rating: LibraryRatingBadgeState?
  let selection: Bool?
  let selectionUnavailable: Bool
  let menu: [LibraryItemMenuEntry]

  @MainActor init(
    item: ReadableItem, state: LibraryScreenState, context: LibraryItemActionContext
  ) {
    let input = state.input
    id = item.id
    if input.preferIssueLabels {
      title = input.includeSeriesInIssueLabels
        ? itemMixedIssueBrowsePrimaryText(item: item) : itemSeriesBrowsePrimaryText(item: item)
    } else {
      title = itemPrimaryText(item: item)
    }
    let summary = context.progressByItemId[item.id]
    if input.sortMode == .PAGES && input.showSortControl {
      metaLabel = state.lengthLabel(for: item)
    } else {
      let issues = item.issueCount.map { $0 == 1 ? "1 issue" : "\($0) issues" }
      let label = try? summary?.tileLabel
      metaLabel = nonblank([issues, label].compactMap { $0 }.joined(separator: " · "))
    }
    variant = libraryGridCoverImageVariant(gridCellSizeDp: input.gridCellSizeDp)
    coverURL = state.coverURL(item, variant)
    placeholder = JacketInputs(item)
    comic = item.isComic
    series = (item.issueCount ?? 0) > 1
    downloaded = context.isDownloaded(item: item)
    read = summary?.isComplete == true
    fadeRead = input.fadeReadItems
    size = LibraryCoverSize.of(gridCellSizeDp: input.gridCellSizeDp)
    progress = try? summary?.tileBarFraction
    rating = input.ratings[item.id] ?? state.badges.value.displayRatingByItemId[item.id]
    selection = state.selectionMode ? state.selectedIds.contains { textEquals($0, item.id) } : nil
    selectionUnavailable = state.selectionMode && !state.isSelectable(item)
    menu = state.selectionMode ? [] : libraryItemMenuEntries(
      item: item, context: context, canSelect: state.isSelectable(item),
      canDeleteImported: state.callbacks.onDeleteImported != nil)
  }

  // Compare just the source fields read by libraryCoverPlaceholderSpec. Building
  // the spec here would run its regexes and palette lookup before every diff.
  private struct JacketInputs: Equatable {
    let format: FormatType
    let title: [UInt16]
    let author: [UInt16]?
    let authors: [[UInt16]]
    let writer: [UInt16]?
    let series: [UInt16]?
    let issueTitle: [UInt16]?
    let volume: [UInt16]?
    let number: [UInt16]?

    init(_ item: ReadableItem) {
      format = item.format
      title = textKey(item.title)
      author = item.bookMetadata?.author.map(textKey)
      authors = item.bookMetadata?.authors.map(textKey) ?? []
      let comic = item.comicMetadata
      writer = comic?.writers.first.map(textKey)
      series = comic?.series.map(textKey)
      issueTitle = comic?.issueTitle.map(textKey)
      volume = comic?.volume.map(textKey)
      number = comic?.issueNumber.map(textKey)
    }
  }

  static func == (lhs: Self, rhs: Self) -> Bool {
    textEquals(lhs.id, rhs.id) && textEquals(lhs.title, rhs.title)
      && lhs.metaLabel.map(textKey) == rhs.metaLabel.map(textKey)
      && lhs.coverURL.map(textKey) == rhs.coverURL.map(textKey)
      && lhs.variant == rhs.variant && lhs.placeholder == rhs.placeholder
      && lhs.comic == rhs.comic && lhs.series == rhs.series && lhs.downloaded == rhs.downloaded
      && lhs.read == rhs.read && lhs.fadeRead == rhs.fadeRead && lhs.size == rhs.size
      && lhs.progress == rhs.progress && lhs.rating == rhs.rating && lhs.selection == rhs.selection
      && lhs.selectionUnavailable == rhs.selectionUnavailable && lhs.menu == rhs.menu
  }
}

public struct LibraryGridCoverCard: View, Equatable {
  let model: LibraryGridCellModel
  let state: LibraryScreenState
  // Borrow the page's storage for the existing cover renderer. Neither the page nor
  // its metadata participates in SwiftUI diffing. Actions resolve the current row.
  let source: ArraySlice<ReadableItem>
  let index: Int?

  public init(item: ReadableItem, state: LibraryScreenState) {
    self.init(model: .init(item: item, state: state, context: state.effectiveContext),
              state: state, source: [item], index: nil)
  }

  init(model: LibraryGridCellModel, state: LibraryScreenState, source: ArraySlice<ReadableItem>, index: Int?) {
    self.model = model
    self.state = state
    self.source = source
    self.index = index
  }

  public nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.state === rhs.state && lhs.index == rhs.index && lhs.model == rhs.model
  }

  public var title: String { model.title }
  public var metaLabel: String? { model.metaLabel }

  private func currentItem() -> ReadableItem? {
    if let index, let current = state.item(at: index), textEquals(current.id, model.id) {
      return current
    }
    return source.first
  }

  public var body: some View {
    if let item = source.first {
      LibraryCoverActionCard(
        item: item, title: title, coverImageUrlProvider: { _, _ in model.coverURL },
        imageVariant: model.variant, isDownloaded: model.downloaded, isRead: model.read,
        fadeRead: model.fadeRead, showReadBadge: model.selection == nil,
        showTitle: model.showTitle, supportingText: model.size.byline(for: item, title: title),
        trailingText: metaLabel, reserveTrailingLine: true, gridSize: model.size,
        coverPile: model.series && model.comic, progress: model.progress, rating: model.rating,
        selection: model.selection, reserveAction: model.showTitle && !model.menu.isEmpty,
        contextActions: libraryContextActions(model.menu) { action in
          if let item = currentItem() { state.perform(action, item: item) }
        }
      ) {
        if let item = currentItem() { state.tap(item) }
      }
      .disabled(model.selectionUnavailable)
      .onKeyPress(.space) {
        guard let item = currentItem() else { return .ignored }
        if state.selectionMode { state.toggle(item) }
        else if state.canSelect(item) { state.startSelection(item: item) }
        else { return .ignored }
        return .handled
      }
      .accessibilityIdentifier("library-grid-card-\(model.id)")
      .overlay(alignment: .bottomTrailing) {
        if model.showTitle && !model.menu.isEmpty {
          AppIconButton(.MoreHoriz, label: "Book actions, \(title)",
            size: AppLayout.iconTouchSize, iconSize: AppLayout.smallIcon
          ) { state.quickBook = currentItem() }
            .offset(x: LibraryGridActionLayout.offset, y: LibraryGridActionLayout.offset)
        }
      }
    }
  }
}
