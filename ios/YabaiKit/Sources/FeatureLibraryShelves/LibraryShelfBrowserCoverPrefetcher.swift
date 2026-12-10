import CoreModel
import FeatureLibrary

internal func shelfBrowserCoverPrefetchTargets(
  visibleItemIndices: [Int], entries: [LibraryShelfBrowserEntry], variant: LibraryCoverImageVariant,
  isScrollInProgress: Bool, scrollDirection: ShelfBrowserCoverPrefetchScrollDirection,
  maxTargetsWhileScrolling: Int,
  coverPrefetchKeyProvider: (ReadableItem, LibraryCoverImageVariant) -> String?
) throws -> [ShelfBrowserCoverPrefetchTarget] {
  let targets = distinctBy(
    visibleItemIndices.compactMap { index -> ShelfBrowserCoverPrefetchTarget? in
      // Validate before subtracting to avoid a Swift overflow for out-of-range input.
      guard index >= ShelfBrowserLeadingRows, index - ShelfBrowserLeadingRows < entries.count else {
        return nil
      }
      let item = entries[index - ShelfBrowserLeadingRows].item
      guard let key = nonblank(coverPrefetchKeyProvider(item, variant)), item.sourceType != .LOCAL
      else { return nil }
      return ShelfBrowserCoverPrefetchTarget(item: item, prefetchKey: key, variant: variant)
    }
  ) { textKey($0.prefetchKey) }
  if !isScrollInProgress || maxTargetsWhileScrolling >= targets.count { return targets }
  guard maxTargetsWhileScrolling >= 0 else { throw ShelfPrefetchError.negativeLimit }
  return scrollDirection == .Forward
    ? Array(targets.suffix(maxTargetsWhileScrolling))
    : Array(targets.prefix(maxTargetsWhileScrolling))
}
internal func shelfBrowserCoverImageVariant(showListView: Bool, gridCellSizeDp: Int)
  -> LibraryCoverImageVariant
{
  showListView ? .ShelfRow : libraryGridCoverImageVariant(gridCellSizeDp: gridCellSizeDp)
}
internal struct ShelfBrowserCoverPrefetchTarget: Hashable, Sendable {
  let item: ReadableItem
  let prefetchKey: String
  let variant: LibraryCoverImageVariant
  static func == (a: Self, b: Self) -> Bool {
    a.item == b.item && textEquals(a.prefetchKey, b.prefetchKey) && a.variant == b.variant
  }
  func hash(into h: inout Hasher) {
    h.combine(item)
    h.combine(textKey(prefetchKey))
    h.combine(variant)
  }
}
internal struct ShelfBrowserCoverPrefetchRequest: Hashable, Sendable {
  let visibleItemIndices: [Int]
  let isScrollInProgress: Bool
  let scrollDirection: ShelfBrowserCoverPrefetchScrollDirection
}
internal enum ShelfBrowserCoverPrefetchScrollDirection: String, CaseIterable, Hashable, Sendable {
  case Forward, Backward, Idle
}
internal let ShelfBrowserLeadingRows = 1
internal let ShelfBrowserCoverPrefetchMaxTargetsWhileScrolling = 6
internal let ShelfBrowserCoverPrefetchDelayMillis = 48
internal let ShelfBrowserCoverPrefetchStaggerMillis = 16
internal let ShelfBrowserCoverPrefetchScrollDelayMillis = 96
internal let ShelfBrowserCoverPrefetchScrollStaggerMillis = 32
