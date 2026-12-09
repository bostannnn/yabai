import CoreModel

internal struct RemoteCoverPrefetchTarget: Hashable, Sendable {
  var item: ReadableItem
  var prefetchKey: String
  var variant: LibraryCoverImageVariant
}
internal struct VisibleRemoteCoverPrefetchRequest: Hashable, Sendable {
  var visibleGridItemIndices: [Int]
  var isScrollInProgress: Bool
  var scrollDirection: RemoteCoverPrefetchScrollDirection
}
internal enum RemoteCoverPrefetchScrollDirection: Hashable, Sendable {
  case Forward, Backward, Idle
}
internal let REMOTE_COVER_PREFETCH_DELAY_MILLIS: Int64 = 48
internal let REMOTE_COVER_PREFETCH_STAGGER_MILLIS: Int64 = 16
internal let REMOTE_COVER_PREFETCH_SCROLL_DELAY_MILLIS: Int64 = 96
internal let REMOTE_COVER_PREFETCH_SCROLL_STAGGER_MILLIS: Int64 = 32
internal func unsignaledRemoteCoverPrefetchTargets(
  targets: [RemoteCoverPrefetchTarget], signaledPrefetchKeys: ModelStringSet
) -> [RemoteCoverPrefetchTarget] {
  targets.filter { !signaledPrefetchKeys.contains($0.prefetchKey) }
}
internal func visibleRemoteCoverPrefetchTargets(
  visibleGridItemIndices: [Int], itemIndexOffset: Int, items: [ReadableItem?],
  variant: LibraryCoverImageVariant, isScrollInProgress: Bool,
  scrollDirection: RemoteCoverPrefetchScrollDirection, maxTargetsWhileScrolling: Int,
  coverPrefetchKeyProvider: (ReadableItem, LibraryCoverImageVariant) -> String?
) throws -> [RemoteCoverPrefetchTarget] {
  let targets = distinctBy(
    visibleGridItemIndices.compactMap { index -> RemoteCoverPrefetchTarget? in
      let slot = index - itemIndexOffset
      guard items.indices.contains(slot), let item = items[slot],
        let key = nonblank(coverPrefetchKeyProvider(item, variant)),
        shouldPrefetchRemoteCover(item: item)
      else { return nil }
      return RemoteCoverPrefetchTarget(item: item, prefetchKey: key, variant: variant)
    }
  ) { textKey($0.prefetchKey) }
  if !isScrollInProgress || maxTargetsWhileScrolling >= targets.count { return targets }
  guard maxTargetsWhileScrolling >= 0 else { throw LibraryNumberError.invalidRange }
  return scrollDirection == .Forward
    ? Array(targets.suffix(maxTargetsWhileScrolling))
    : Array(targets.prefix(maxTargetsWhileScrolling))
}

extension RemoteCoverPrefetchTarget {
  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.item == rhs.item
      && textKey(lhs.prefetchKey) == textKey(rhs.prefetchKey)
      && lhs.variant == rhs.variant
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(self.item)
    hasher.combine(textKey(self.prefetchKey))
    hasher.combine(self.variant)
  }
}
