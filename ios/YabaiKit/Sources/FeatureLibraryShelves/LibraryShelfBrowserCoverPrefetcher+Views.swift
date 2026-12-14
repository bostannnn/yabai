import CoreModel
import FeatureLibrary
import Observation

@MainActor @Observable public final class ShelfBrowserVisibleCoverPrefetcher {
  @ObservationIgnored private var context: [UInt16] = []
  @ObservationIgnored private var variant: LibraryCoverImageVariant?
  @ObservationIgnored private var signaled = LibraryCoverPrefetchHistory()
  @ObservationIgnored private var pass = 0
  public init() {}
  public func cancel() { pass += 1 }
  func run(context: String, generation: Int64, entries: [LibraryShelfBrowserEntry],
           request: ShelfBrowserCoverPrefetchRequest, variant: LibraryCoverImageVariant,
           key: LibraryCoverURLProvider, visible: LibraryCoverVisibleAction,
           sleep: LibraryScreenSleep = libraryScreenSleep) async throws {
    if self.context != textKey(context) || self.variant != variant {
      self.context = textKey(context); self.variant = variant; signaled = LibraryCoverPrefetchHistory()
    }
    pass += 1; let ticket = pass
    // Generation reruns the effect, not the remembered set; the provider supplies versioned keys.
    let targets = try shelfBrowserCoverPrefetchTargets(visibleItemIndices: request.visibleItemIndices,
      entries: entries, variant: variant, isScrollInProgress: request.isScrollInProgress,
      scrollDirection: request.scrollDirection, maxTargetsWhileScrolling: ShelfBrowserCoverPrefetchMaxTargetsWhileScrolling,
      coverPrefetchKeyProvider: key).filter { !signaled.contains($0.prefetchKey, item: $0.item, variant: variant) }
    guard !targets.isEmpty else { try Task.checkCancellation(); return }
    try await sleep(Int64(request.isScrollInProgress ? ShelfBrowserCoverPrefetchScrollDelayMillis : ShelfBrowserCoverPrefetchDelayMillis))
    for target in targets {
      try Task.checkCancellation()
      guard ticket == pass else { return }
      signaled.insert(target.prefetchKey, item: target.item, variant: variant); visible(target.item, target.variant)
      try await sleep(Int64(request.isScrollInProgress ? ShelfBrowserCoverPrefetchScrollStaggerMillis : ShelfBrowserCoverPrefetchStaggerMillis))
    }
    try Task.checkCancellation()
  }
}
