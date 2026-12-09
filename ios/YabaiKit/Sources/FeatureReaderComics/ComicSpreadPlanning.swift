import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public struct ComicSpreadPlanningUpdate: Hashable, Sendable, ModelCopying {
  public var metadataByPageId: ModelStringMap<ComicPageMetadata>
  public var failureCountsByPageId: ModelStringMap<Int>
  public var degradedPageIds: ModelStringSet
  public var shouldRetry: Bool
  public init(
    metadataByPageId: ModelStringMap<ComicPageMetadata>, failureCountsByPageId: ModelStringMap<Int>,
    degradedPageIds: ModelStringSet, shouldRetry: Bool
  ) {
    self.metadataByPageId = metadataByPageId
    self.failureCountsByPageId = failureCountsByPageId
    self.degradedPageIds = degradedPageIds
    self.shouldRetry = shouldRetry
  }
}

private func windowedPageIndexes(pageCount: Int, startInclusive: Int, endInclusive: Int) -> [Int] {
  if pageCount <= 0 { return [] }
  let start = clamped(startInclusive, 0, pageCount - 1)
  let end = clamped(endInclusive, 0, pageCount - 1)
  return start <= end ? Array(start...end) : []
}
public func requiredMetadataIndexes(currentPage: Int, pageCount: Int, useDoublePageSpreads: Bool)
  -> [Int]
{
  if pageCount <= 0 { return [] }
  let safe = clamped(currentPage, 0, pageCount - 1)
  return useDoublePageSpreads
    ? windowedPageIndexes(pageCount: pageCount, startInclusive: safe - 2, endInclusive: safe + 1)
    : [safe]
}
public func backgroundMetadataIndexes(
  currentPage: Int, pageCount: Int, useDoublePageSpreads: Bool, radius: Int = 2, lookahead: Int = 4
) -> [Int] {
  if pageCount <= 0 { return [] }
  let safe = clamped(currentPage, 0, pageCount - 1)
  if useDoublePageSpreads {
    return windowedPageIndexes(
      pageCount: pageCount, startInclusive: safe - radius, endInclusive: safe + lookahead)
  }
  var result = [safe]
  if radius > 0 {
    for i in 1...radius {
      result += [clamped(safe + i, 0, pageCount - 1), clamped(safe - i, 0, pageCount - 1)]
    }
  }
  return distinctBy(result) { $0 }
}
public func applySpreadPlanningResults(
  pages: [ComicPageSpec], requiredIndexes: [Int], loadResults: [(String, ComicPageMetadata?)],
  pageMetadataById: ModelStringMap<ComicPageMetadata>,
  spreadPlanningFailuresById: ModelStringMap<Int>, degradedSpreadPlanningPageIds: ModelStringSet,
  maxMetadataRetries: Int
) throws -> ComicSpreadPlanningUpdate {
  guard requiredIndexes.allSatisfy({ pages.indices.contains($0) }) else {
    throw ComicReaderError.invalidArgument("page index out of bounds")
  }
  let required = ModelStringSet(requiredIndexes.map { pages[$0].id })
  var failures = spreadPlanningFailuresById
  var metadata = pageMetadataById
  var degraded = degradedSpreadPlanningPageIds
  for (id, value) in loadResults {
    if let value {
      if !degraded.contains(id) {
        metadata[id] = value
        failures[id] = nil
      }
    } else if required.contains(id) {
      let count = (failures[id] ?? 0) + 1
      if count >= maxMetadataRetries {
        failures[id] = nil
        degraded.insert(id)
      } else {
        failures[id] = count
      }
    }
  }
  return .init(
    metadataByPageId: metadata, failureCountsByPageId: failures, degradedPageIds: degraded,
    shouldRetry: required.contains { metadata[$0] == nil && !degraded.contains($0) })
}
@concurrent public func loadSpreadPlanningMetadata(
  item: ReadableItem, page: ComicPageSpec, pageSource: any ComicPageSource,
  readerWorkCoordinator: ReaderWorkCoordinator? = nil
) async throws -> ComicPageMetadata? {
  do {
    if let m = try await pageSource.loadPageMetadata(item: item, page: page) { return m }
  } catch is CancellationError { throw CancellationError() } catch { try Task.checkCancellation() }
  try await readerWorkCoordinator?.awaitReaderBestEffortWorkAllowed()
  do {
    let result = try await pageSource.loadPageImage(item: item, page: page, priority: .Prefetch)
    return result.image.map { .init(width: $0.width, height: $0.height) }
  } catch is CancellationError { throw CancellationError() } catch {
    try Task.checkCancellation()
    return nil
  }
}
