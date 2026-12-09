import CoreModel
import FeatureReaderCore
import Observation

/// Saveable viewports use literal spread IDs, and survive the pager's zero-prefetch view eviction.
@MainActor @Observable final class ComicPageViewportStore {
  private var saved: ModelStringMap<ComicPageViewportSavedState> = [:]
  func make(pageID: String, clock: any ReaderFrameClock) throws -> ComicPageViewportState {
    if let values = saved[pageID] { return try ComicPageViewportState.restore(values, frameClock: clock) }
    return try ComicPageViewportState(initialScale: 1, initialOffsetX: 0, initialOffsetY: 0, frameClock: clock)
  }
  func save(pageID: String, viewport: ComicPageViewportState) {
    saved[pageID] = viewport.save()
    viewport.stopAnimation()
  }
}
