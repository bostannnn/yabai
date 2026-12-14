import CoreModel
import FeatureLibrary
import Observation

@MainActor @Observable public final class LibraryShelvesPreviewCoverPrefetcher {
  @ObservationIgnored private var context: String?
  @ObservationIgnored private var signaled = LibraryCoverPrefetchHistory()
  @ObservationIgnored private var pass = 0
  public init() {}
  public func run(
    context: String, state: LibraryShelvesState, generation: Int64, enabled: Bool = true,
    variant: LibraryCoverImageVariant, key: LibraryCoverURLProvider,
    visible: LibraryCoverVisibleAction,
    sleep: LibraryScreenSleep = libraryScreenSleep
  ) async throws {
    pass += 1
    let ticket = pass
    if self.context.map({ !textEquals($0, context) }) ?? true {
      self.context = context
      signaled = LibraryCoverPrefetchHistory()
    }
    guard enabled else { return }
    // Generation is an effect input: refresh the provider's versioned keys on every pass.
    let targets = try shelfPreviewCoverPrefetchTargets(
      sections: [
        state.continueReading.map(\.item), state.nextInSeries.map(\.item),
        state.recentlyFinished.map(\.item),
      ],
      itemLimitPerSection: ShelfPreviewItemLimit, variant: variant, coverPrefetchKeyProvider: key
    ).filter { !signaled.contains($0.prefetchKey, item: $0.item, variant: variant) }
    for (index, target) in targets.enumerated() {
      if index > 0 { try await sleep(Int64(SHELF_PREVIEW_PREFETCH_STAGGER_MILLIS)) }
      try Task.checkCancellation()
      guard ticket == pass else { return }
      signaled.insert(target.prefetchKey, item: target.item, variant: variant)
      visible(target.item, variant)
    }
  }
}
