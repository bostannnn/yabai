import CoreModel
import FeatureReaderPreferences
import SwiftUI
import YabaiUI

private func issueCountLabel(_ count: Int) -> String { count == 1 ? "1 issue" : "\(count) issues" }

struct GridLabels {
  let metadata: String?
  let spokenProgress: String?
  let countOnCover: Int?
}

func gridLabels(
  coverSize: LibraryCoverSize, progress: ItemProgressSummary?, lengthLabel: String?,
  seriesIssueCount: Int?, rating: LibraryRatingBadgeState?
) -> GridLabels {
  let label = try? progress?.tileLabel
  let barOnly = (coverSize == .Small || coverSize == .Tiny) && label?.hasSuffix("%") == true
    && (try? progress?.tileBarFraction) != nil
  let parts = [seriesIssueCount.map(issueCountLabel), barOnly ? nil : label,
               progress?.isComplete == true ? rating?.mark : nil]
  return GridLabels(
    metadata: lengthLabel ?? nonblank(parts.compactMap { $0 }.joined(separator: " · ")),
    spokenProgress: barOnly ? label : nil, countOnCover: coverSize.showsTitle ? nil : seriesIssueCount)
}

extension ReadableItem {
  func repeatsNumber(title: String, issueTitle: String) -> Bool {
    guard !textEquals(title, itemPrimaryText(item: self)), let metadata = comicMetadata else { return false }
    let rest = withoutSeriesPrefix(issueTitle, metadata.series.map(trimmed))
    return nonblank(withoutIssueNumberPrefix(rest, metadata.volumeNumber() ?? metadata.issueNumber)) == nil
  }

  func gridByline(variant: LibraryCoverImageVariant, title: String) -> String? {
    guard variant == .GridLarge || variant == .GridExtraLarge,
      let line = librarySecondaryText(), !textEquals(line, title),
      !textEquals(line, issueCount.map(issueCountLabel) ?? ""),
      !repeatsNumber(title: title, issueTitle: line) else { return nil }
    return line
  }
}

/// The jacket also draws a generated placeholder while the image loads. Keep its
/// inputs in the comparison, even when the title below the cover is hidden.
struct LibraryGridCellModel: Equatable {
  let id: String
  let title: String
  let labels: GridLabels
  var metaLabel: String? { labels.metadata ?? labels.spokenProgress }
  let comicSeries: Bool
  let pileToStart: Bool
  let coverURL: String?
  let variant: LibraryCoverImageVariant
  private let placeholder: JacketInputs
  let comic: Bool
  let series: Bool
  let outOfReach: Bool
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
    size = LibraryCoverSize.of(gridCellSizeDp: input.gridCellSizeDp)
    rating = input.ratings[item.id] ?? state.badges.value.displayRatingByItemId[item.id]
    let length = input.sortMode == .PAGES && input.showSortControl ? state.lengthLabel(for: item) : nil
    labels = gridLabels(coverSize: size, progress: summary, lengthLabel: length,
                        seriesIssueCount: item.issueCount, rating: rating)
    comicSeries = item.isComicSeries
    pileToStart = item.isComicSeries && context.seriesReadingDirectionFor(item) == .rtl
    variant = libraryGridCoverImageVariant(gridCellSizeDp: input.gridCellSizeDp)
    coverURL = state.coverURL(item, variant)
    placeholder = JacketInputs(item)
    comic = item.isComic
    series = (item.issueCount ?? 0) > 1
    outOfReach = context.isOutOfReach(item: item)
    downloaded = context.isDownloaded(item: item)
    read = summary?.isComplete == true
    fadeRead = input.fadeReadItems
    progress = try? summary?.tileBarFraction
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
      && lhs.labels.metadata.map(textKey) == rhs.labels.metadata.map(textKey)
      && lhs.labels.spokenProgress == rhs.labels.spokenProgress
      && lhs.labels.countOnCover == rhs.labels.countOnCover
      && lhs.comicSeries == rhs.comicSeries && lhs.pileToStart == rhs.pileToStart
      && lhs.coverURL.map(textKey) == rhs.coverURL.map(textKey)
      && lhs.variant == rhs.variant && lhs.placeholder == rhs.placeholder
      && lhs.comic == rhs.comic && lhs.series == rhs.series && lhs.downloaded == rhs.downloaded
      && lhs.outOfReach == rhs.outOfReach && lhs.read == rhs.read && lhs.fadeRead == rhs.fadeRead && lhs.size == rhs.size
      && lhs.progress == rhs.progress && lhs.rating == rhs.rating && lhs.selection == rhs.selection
      && lhs.selectionUnavailable == rhs.selectionUnavailable && lhs.menu == rhs.menu
  }
}

#if DEBUG
extension EnvironmentValues {
  @Entry var seriesTileBody: PileBodyProbe? = nil
}
#endif

public struct LibraryGridCoverCard: View, Equatable {
  @Environment(\.bookOrigin) private var origin
  @Environment(\.gridNamespace) private var grid
  #if DEBUG
  @Environment(\.seriesTileBody) private var bodyRan
  #endif
  private let entry: LibrarySeriesStackEntry?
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
    entry = model.comicSeries ? state.seriesStacks.entry(for: model.id) : nil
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

  private var gridActions: [AppContextAction] {
    guard !model.menu.isEmpty else { return [] }
    let quick = AppContextAction(id: "book-actions", title: "Book actions") {
      state.quickBook = currentItem()
    }
    return [quick] + libraryContextActions(model.menu) { action in
      guard let item = currentItem() else { return }
      if action == .bookPage, let grid {
        origin?.wrappedValue = LoopSheetOrigin(namespace: grid, key: textKey(item.id))
      }
      state.perform(action, item: item)
    }
  }

  public var body: some View {
    if let item = source.first {
      #if DEBUG
      let _ = bodyRan?.record("tile-" + model.id)
      #endif
      let stack = entry?.stack
      LibraryCoverActionCard(
        item: item, title: title, coverImageUrlProvider: { jacket, variant in
          textEquals(jacket.id, model.id) ? model.coverURL : state.coverURL(jacket, variant)
        },
        imageVariant: model.variant, isDownloaded: model.downloaded, isRead: model.read,
        fadeRead: model.fadeRead, outOfReach: model.outOfReach, showReadBadge: model.selection == nil,
        showTitle: model.showTitle, supportingText: model.size.byline(for: item, title: title),
        trailingText: model.labels.metadata, reserveTrailingLine: true, gridSize: model.size,
        coverPile: model.series && model.comicSeries, stack: stack, pileToStart: model.pileToStart,
        onCoverVisible: state.onCoverVisible, countOnCover: model.labels.countOnCover,
        spokenProgress: model.labels.spokenProgress, progress: model.progress, rating: model.rating,
        selection: model.selection, reserveAction: !model.menu.isEmpty,
        contextActions: gridActions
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
    }
  }
}
