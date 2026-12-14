import CoreModel
import FeatureReaderCore
import Observation

/// Saveable viewports use the displayed pages, and survive the pager's zero-prefetch view eviction.
@MainActor @Observable final class ComicPageViewportStore {
  private var saved: [ComicSpreadContentKey: ComicPageViewportSavedState] = [:]
  func make(pageID: ComicSpreadContentKey, clock: any ReaderFrameClock) throws -> ComicPageViewportState {
    if let values = saved[pageID] { return try ComicPageViewportState.restore(values, frameClock: clock) }
    return try ComicPageViewportState(initialScale: 1, initialOffsetX: 0, initialOffsetY: 0, frameClock: clock)
  }
  func save(pageID: ComicSpreadContentKey, viewport: ComicPageViewportState) {
    saved[pageID] = viewport.save()
    viewport.stopAnimation()
  }
}
