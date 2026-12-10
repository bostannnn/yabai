import CoreModel
import SwiftUI
import YabaiUI

public struct LibraryGridCoverCard: View {
  let item: ReadableItem
  let state: LibraryScreenState
  public init(item: ReadableItem, state: LibraryScreenState) {
    self.item = item
    self.state = state
  }
  public var title: String {
    if state.input.preferIssueLabels {
      return state.input.includeSeriesInIssueLabels
        ? itemMixedIssueBrowsePrimaryText(item: item) : itemSeriesBrowsePrimaryText(item: item)
    }
    return itemPrimaryText(item: item)
  }
  public var metaLabel: String? {
    if state.input.sortMode == .PAGES && state.input.showSortControl {
      return libraryLengthLabel(
        pageCount: state.input.pageCounts.pageCountOf(item: item), seriesIssueCount: item.issueCount
      )
    }
    let series = item.issueCount.map { $0 == 1 ? "1 issue" : "\($0) issues" }
    let progress = try? state.effectiveContext.progressByItemId[item.id]?.tileLabel
    return nonblank([series, progress].compactMap { $0 }.joined(separator: " · "))
  }
  public var body: some View {
    let context = state.effectiveContext
    let progress = context.progressByItemId[item.id]
    LibraryCoverActionCard(
      item: item, title: title, coverImageUrlProvider: state.coverURL,
      imageVariant: libraryGridCoverImageVariant(gridCellSizeDp: state.input.gridCellSizeDp),
      isDownloaded: context.isDownloaded(item: item),
      isRead: progress?.isComplete == true, fadeRead: state.input.fadeReadItems,
      showReadBadge: !state.selectionMode,
      showTitle: LibraryCoverSize.of(gridCellSizeDp: state.input.gridCellSizeDp).showsTitle,
      trailingText: metaLabel, reserveTrailingLine: true,
      coverPile: (item.issueCount ?? 0) > 1 && item.isComic,
      progress: try? progress?.tileBarFraction, rating: state.effectiveRatings[item.id],
      selection: state.selectionMode ? ModelStringSet(state.selectedIds).contains(item.id) : nil,
      contextActions: state.selectionMode ? [] : state.contextActions(for: item)
    ) { state.tap(item) }
    .accessibilityIdentifier("library-grid-card-\(item.id)")
  }
}
