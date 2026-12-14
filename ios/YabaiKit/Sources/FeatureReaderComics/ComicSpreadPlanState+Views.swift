import CoreModel
import FeatureReaderCore
import Observation

@MainActor @Observable public final class ComicSpreadPlanController {
  public private(set) var state = ComicSpreadPlanState(metadataByPageId: [:])
  public private(set) var failures: ModelStringMap<Int> = [:]
  public private(set) var degraded: ModelStringSet = []
  private var pages: [ComicPageSpec] = []
  private let sleep: ComicReaderSleep
  public init(sleep: @escaping ComicReaderSleep = comicReaderSleep) { self.sleep = sleep }
  public func reset(pages: [ComicPageSpec]) {
    guard self.pages != pages else { return }
    self.pages = pages; state = .init(metadataByPageId: [:]); failures = [:]; degraded = []
  }
  public func load(item: ReadableItem, pages: [ComicPageSpec], source: any ComicPageSource,
                   currentPage: Int, useDoublePageSpreads: Bool, enabled: Bool,
                   coordinator: ReaderWorkCoordinator? = nil) async throws {
    reset(pages: pages)
    guard enabled else { return }
    let required = requiredMetadataIndexes(currentPage: currentPage, pageCount: pages.count, useDoublePageSpreads: useDoublePageSpreads)
    while true {
      try Task.checkCancellation()
      let targets = backgroundMetadataIndexes(currentPage: currentPage, pageCount: pages.count,
        useDoublePageSpreads: useDoublePageSpreads).filter {
          state.metadataByPageId[pages[$0].id] == nil && !degraded.contains(pages[$0].id)
        }
      if targets.isEmpty { return }
      let results = try await withThrowingTaskGroup(of: (Int, ComicPageMetadata?).self) { group in
        for index in targets {
          group.addTask { (index, try await loadSpreadPlanningMetadata(item: item, page: pages[index], pageSource: source, readerWorkCoordinator: coordinator)) }
        }
        var result: [(Int, ComicPageMetadata?)] = []
        for try await value in group { result.append(value) }
        return result.sorted { $0.0 < $1.0 }.map { (pages[$0.0].id, $0.1) }
      }
      try Task.checkCancellation()
      let update = try applySpreadPlanningResults(pages: pages, requiredIndexes: required,
        loadResults: results, pageMetadataById: state.metadataByPageId,
        spreadPlanningFailuresById: failures, degradedSpreadPlanningPageIds: degraded,
        maxMetadataRetries: SpreadPlanningMaxMetadataRetries)
      state = .init(metadataByPageId: update.metadataByPageId)
      failures = update.failureCountsByPageId; degraded = update.degradedPageIds
      if !update.shouldRetry { return }
      try await sleep(SpreadPlanningRetryDelayMillis)
    }
  }
}
