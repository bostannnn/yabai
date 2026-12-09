import CoreModel
import DataStump
import Foundation

public struct StumpPartialCatalogFetchResult: Hashable, Sendable, ModelCopying {
  public var fetch: RemoteCatalogFetch<StumpMediaCatalogEntry>
  public var warning: StumpPartialCatalogWarning?
  public init(
    fetch: RemoteCatalogFetch<StumpMediaCatalogEntry>, warning: StumpPartialCatalogWarning? = nil
  ) {
    self.fetch = fetch
    self.warning = warning
  }
}

public struct StumpPartialCatalogWarning: Hashable, Sendable, ModelCopying {
  public var failedSeriesCount: Int
  public var incompleteSeriesCount: Int
  public var preservedItemCount: Int
  public var firstFailureMessage: String?
  public var firstGraphQlMessage: String?
  public var affectedSeriesCount: Int { failedSeriesCount + incompleteSeriesCount }
  public init(
    failedSeriesCount: Int, incompleteSeriesCount: Int, preservedItemCount: Int,
    firstFailureMessage: String? = nil, firstGraphQlMessage: String? = nil
  ) {
    self.failedSeriesCount = failedSeriesCount
    self.incompleteSeriesCount = incompleteSeriesCount
    self.preservedItemCount = preservedItemCount
    self.firstFailureMessage = firstFailureMessage
    self.firstGraphQlMessage = firstGraphQlMessage
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.failedSeriesCount == rhs.failedSeriesCount
      && lhs.incompleteSeriesCount == rhs.incompleteSeriesCount
      && lhs.preservedItemCount == rhs.preservedItemCount
      && lhs.firstFailureMessage.map(textKey) == rhs.firstFailureMessage.map(textKey)
      && lhs.firstGraphQlMessage.map(textKey) == rhs.firstGraphQlMessage.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(failedSeriesCount)
    hasher.combine(incompleteSeriesCount)
    hasher.combine(preservedItemCount)
    hasher.combine(firstFailureMessage.map(textKey))
    hasher.combine(firstGraphQlMessage.map(textKey))
  }
}

public func fetchStumpCatalogWithPartialSeriesRecovery(
  api: any StumpApi, accessToken: String, libraries: [Library],
  remoteCatalogWriter: any RemoteCatalogWriter,
  onProgress: @escaping @Sendable (String, Float) -> Void
) async throws -> StumpPartialCatalogFetchResult {
  onProgress("Loading Stump series...", 0.15)
  var series: [StumpSeriesEntry] = []
  for library in libraries {
    guard let remoteId = library.remoteId else { continue }
    series += try await api.getSeries(accessToken: accessToken, libraryId: remoteId)
  }
  let results = try await fetchSeriesEntriesWithProgress(
    sourceLabel: "Stump", series: series, onProgress: onProgress
  ) { series in
    [try await fetchStumpSeriesDetail(api: api, accessToken: accessToken, series: series)]
  }
  let fetchedEntries = results.flatMap(\.entries)
  let failedSeries = results.compactMap(\.failedSeries)
  let incompleteSeries = results.compactMap(\.incompleteSeries)
  let errors = results.flatMap(\.graphQlErrors)
  let affectedSeriesIds = ModelStringSet(
    failedSeries.map { $0.series.id } + incompleteSeries.map(\.id))
  let preservedEntries = try await preserveExistingStumpEntries(
    remoteCatalogWriter: remoteCatalogWriter, affectedSeriesIds: affectedSeriesIds,
    fetchedEntries: fetchedEntries)
  let warning: StumpPartialCatalogWarning? =
    failedSeries.isEmpty && incompleteSeries.isEmpty
    ? nil
    : StumpPartialCatalogWarning(
      failedSeriesCount: failedSeries.count, incompleteSeriesCount: incompleteSeries.count,
      preservedItemCount: preservedEntries.count,
      firstFailureMessage: failedSeries.first.flatMap { failure in
        // Error has no message requirement. Keep an absent message absent; the Stump errors and
        // URLSession errors expose their message through LocalizedError/NSError respectively.
        (failure.throwable as? any LocalizedError)?.errorDescription
          ?? (failure.throwable as NSError).userInfo[NSLocalizedDescriptionKey] as? String
      },
      firstGraphQlMessage: errors.first?.displayMessage)
  // Cache recovery awaits after the detail group has finished; it may ignore cancellation too.
  try Task.checkCancellation()
  return StumpPartialCatalogFetchResult(
    fetch: RemoteCatalogFetch(libraries: libraries, entries: fetchedEntries + preservedEntries),
    warning: warning)
}

private func fetchStumpSeriesDetail(
  api: any StumpApi, accessToken: String, series: StumpSeriesEntry
) async throws -> StumpSeriesDetailFetchResult {
  do {
    let result = try await api.getSeriesDetailResult(accessToken: accessToken, series: series)
    return StumpSeriesDetailFetchResult(
      entries: result.isIncomplete
        ? result.entries.map { entry in
          var entry = entry
          entry.isExplicitUnreadReset = false
          return entry
        } : result.entries,
      incompleteSeries: result.isIncomplete ? series : nil, graphQlErrors: result.errors)
  } catch let error as StumpUnauthorizedException {
    throw error
  } catch let error as CancellationError {
    throw error
  } catch {
    return StumpSeriesDetailFetchResult(
      entries: [], failedSeries: FailedStumpSeriesDetail(series: series, throwable: error))
  }
}

private func preserveExistingStumpEntries(
  remoteCatalogWriter: any RemoteCatalogWriter, affectedSeriesIds: ModelStringSet,
  fetchedEntries: [StumpMediaCatalogEntry]
) async throws -> [StumpMediaCatalogEntry] {
  if affectedSeriesIds.isEmpty { return [] }
  let fetchedItemIds = ModelStringSet(fetchedEntries.map { $0.item.id })
  return try await remoteCatalogWriter.getItemsForSourceType(sourceType: .STUMP).filter {
    $0.remoteFileType.map(affectedSeriesIds.contains) == true && !fetchedItemIds.contains($0.id)
  }.map { StumpMediaCatalogEntry(item: $0, progress: nil, isExplicitUnreadReset: false) }
}

private struct StumpSeriesDetailFetchResult: Sendable {
  var entries: [StumpMediaCatalogEntry]
  var failedSeries: FailedStumpSeriesDetail? = nil
  var incompleteSeries: StumpSeriesEntry? = nil
  var graphQlErrors: [StumpGraphQlErrorDetail] = []
}
private struct FailedStumpSeriesDetail: Sendable {
  var series: StumpSeriesEntry
  var throwable: any Error
}
