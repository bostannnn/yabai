import CoreModel
import FeatureLibrary

internal enum ShelfPrefetchError: Error { case negativeLimit }
internal func shelfPreviewCoverPrefetchTargets(
  sections: [[ReadableItem]], itemLimitPerSection: Int, variant: LibraryCoverImageVariant,
  coverPrefetchKeyProvider: (ReadableItem, LibraryCoverImageVariant) -> String?
) throws -> [ShelfPreviewCoverPrefetchTarget] {
  // Kotlin take is evaluated only if there is a section.
  if !sections.isEmpty && itemLimitPerSection < 0 { throw ShelfPrefetchError.negativeLimit }
  let items = distinctBy(sections.flatMap { Array($0.prefix(itemLimitPerSection)) }) {
    textKey($0.id)
  }
  return items.compactMap { item in
    guard item.sourceType != .LOCAL, let key = nonblank(coverPrefetchKeyProvider(item, variant))
    else { return nil }
    return ShelfPreviewCoverPrefetchTarget(item: item, prefetchKey: key)
  }
}
internal struct ShelfPreviewCoverPrefetchTarget: Hashable, Sendable {
  let item: ReadableItem
  let prefetchKey: String
  static func == (a: Self, b: Self) -> Bool {
    a.item == b.item && textEquals(a.prefetchKey, b.prefetchKey)
  }
  func hash(into h: inout Hasher) {
    h.combine(item)
    h.combine(textKey(prefetchKey))
  }
}
internal let SHELF_PREVIEW_PREFETCH_STAGGER_MILLIS = 24
