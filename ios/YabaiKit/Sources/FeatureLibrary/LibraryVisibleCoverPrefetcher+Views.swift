import CoreModel
import Observation

@MainActor @Observable public final class LibraryVisibleCoverPrefetcherState {
  @ObservationIgnored private var context: [UInt16] = []
  @ObservationIgnored private var signaled = ModelStringSet()
  @ObservationIgnored private var pass = 0
  public init() {}
  public func reset(context: String) {
    if self.context != textKey(context) {
      self.context = textKey(context)
      signaled = []
      pass += 1
    }
  }
  public func run(
    context: String, generation: Int64, items: [ReadableItem?], visibleIndices: [Int],
    leadingCount: Int, variant: LibraryCoverImageVariant, scrolling: Bool, forward: Bool,
    limit: Int, key: LibraryCoverURLProvider, visible: LibraryCoverVisibleAction,
    sleep: LibraryScreenSleep = libraryScreenSleep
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
    try await sleep(
      scrolling ? REMOTE_COVER_PREFETCH_SCROLL_DELAY_MILLIS : REMOTE_COVER_PREFETCH_DELAY_MILLIS)
    for target in pending {
      try Task.checkCancellation()
      guard ticket == pass else { return }
      signaled.insert(target.prefetchKey)
      visible(target.item, target.variant)
      try await sleep(
        scrolling
          ? REMOTE_COVER_PREFETCH_SCROLL_STAGGER_MILLIS : REMOTE_COVER_PREFETCH_STAGGER_MILLIS)
    }
  }
}
