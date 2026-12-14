import CoreModel
import Observation

@MainActor @Observable public final class LibraryVisibleCoverPrefetcherState {
  @ObservationIgnored private var context: [UInt16] = []
  @ObservationIgnored private var signaled = LibraryCoverPrefetchHistory()
  @ObservationIgnored private var pass = 0
  public init() {}
  public func reset(context: String) {
    if self.context != textKey(context) {
      self.context = textKey(context)
      signaled = LibraryCoverPrefetchHistory()
      pass += 1
    }
  }
  public func run(
    context: String, generation: Int64, items: [ReadableItem?], visibleIndices: [Int],
    leadingCount: Int, variant: LibraryCoverImageVariant, scrolling: Bool, forward: Bool,
    limit: Int, key: LibraryCoverURLProvider, visible: LibraryCoverVisibleAction,
    sleep: LibraryScreenSleep = libraryScreenSleep
  ) async throws {
    try await deliver(
      context: context, items: items, visibleIndices: visibleIndices, leadingCount: leadingCount,
      variant: variant, scrolling: scrolling, forward: forward, limit: limit,
      key: key, visible: visible, sleep: sleep, alreadyDelayed: false, current: { true })
  }

  fileprivate func deliver(
    context: String, items: [ReadableItem?], visibleIndices: [Int],
    leadingCount: Int, variant: LibraryCoverImageVariant, scrolling: Bool, forward: Bool,
    limit: Int, key: LibraryCoverURLProvider, visible: LibraryCoverVisibleAction,
    sleep: LibraryScreenSleep, alreadyDelayed: Bool, current: () -> Bool
  ) async throws {
    reset(context: context)
    pass += 1
    let ticket = pass
    // generation is an effect key; the provider supplies the new versioned keys.
    let targets = try visibleRemoteCoverPrefetchTargets(
      visibleGridItemIndices: visibleIndices,
      itemIndexOffset: leadingCount, items: items, variant: variant, isScrollInProgress: scrolling,
      scrollDirection: scrolling ? (forward ? .Forward : .Backward) : .Idle,
      maxTargetsWhileScrolling: limit, coverPrefetchKeyProvider: key)
    let pending = unsignaledRemoteCoverPrefetchTargets(
      targets: targets, signaledPrefetchKeys: signaled)
    guard !pending.isEmpty else { return }
    if !alreadyDelayed {
      try await sleep(
        scrolling ? REMOTE_COVER_PREFETCH_SCROLL_DELAY_MILLIS : REMOTE_COVER_PREFETCH_DELAY_MILLIS)
    }
    for target in pending {
      try Task.checkCancellation()
      guard ticket == pass, current() else { return }
      signaled.insert(target.prefetchKey, item: target.item, variant: variant)
      visible(target.item, target.variant)
      try await sleep(
        scrolling
          ? REMOTE_COVER_PREFETCH_SCROLL_STAGGER_MILLIS : REMOTE_COVER_PREFETCH_STAGGER_MILLIS)
    }
  }
}

extension LibraryScreenState {
  // A single screen task per phase and page generation. A fling moves the
  // deadline without building throwaway target lists or restarting SwiftUI tasks.
  func observePrefetch(generation: Int64) async throws {
    let start = ContinuousClock.now
    let moving = scrolling
    let delay = moving ? REMOTE_COVER_PREFETCH_SCROLL_DELAY_MILLIS : REMOTE_COVER_PREFETCH_DELAY_MILLIS
    let changes = Observations { self.prefetchChange }
    for await change in changes {
      try await Task.sleep(until: max(start, change) + .milliseconds(delay), clock: .continuous)
      try Task.checkCancellation()
      guard scrolling == moving else { return }
      guard change == prefetchChange else { continue }
      let leading = leadingCount
      let visible = visibleIndices.compactMap { item(at: $0 - leading) }
      try await prefetch.deliver(
        context: input.browseContextKey, items: visible.map(Optional.some),
        visibleIndices: Array(visible.indices), leadingCount: 0,
        variant: libraryGridCoverImageVariant(gridCellSizeDp: input.gridCellSizeDp),
        scrolling: moving, forward: scrollingForward, limit: input.gridCellSizeDp <= 140 ? 2 : 4,
        key: prefetchKey, visible: onCoverVisible, sleep: libraryScreenSleep,
        alreadyDelayed: true, current: { self.prefetchChange == change && self.scrolling == moving })
    }
  }
}
