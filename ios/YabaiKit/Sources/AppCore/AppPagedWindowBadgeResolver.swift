import CoreModel
import DataRepository
import FeatureLibrary
import FeatureReaderCore
import Foundation
import os

public struct AppPagedWindowBadgeResolver: Sendable {
  private let lookup: any ReadableItemLookup
  private let assembler: AppLibraryStateAssembler
  private let store: any ReaderSessionStore
  public init(
    readableItemLookup: any ReadableItemLookup, libraryStateAssembler: AppLibraryStateAssembler,
    readerSessionStore: any ReaderSessionStore
  ) {
    lookup = readableItemLookup
    assembler = libraryStateAssembler
    store = readerSessionStore
  }
  public func resolve(
    source: SourceType, rootItems: [ReadableItem], ratingByItemId: ModelStringMap<Int>,
    downloadingItemIds: ModelStringSet
  ) async throws -> LibraryWindowBadges {
    guard !rootItems.isEmpty else { return .init() }
    let start = ContinuousClock.now
    let members = try await lookup.getMemberItemsForRoots(
      source: source, rootIds: rootItems.map(\.id))
    let fetched = ContinuousClock.now
    let groups = try deriveSeriesGrouping(sourceType: source, items: members)
    let window = distinctBy(rootItems + members) { textKey($0.id) }
    let progress = try assembler.summaries(window, from: store)
    let summarized = ContinuousClock.now
    let local = try await assembler.computeRemoteItemLocalState(items: window)
    let scanned = ContinuousClock.now
    let result = computeLibraryWindowBadges(
      source: source, rootItems: rootItems, issuesBySeriesKey: groups.issuesBySeriesKey,
      memberItems: members, progressByItemId: progress, ratingByItemId: ratingByItemId,
      downloadedItemIds: local.downloadedItemIds,
      locallyAvailableItemIds: local.locallyAvailableItemIds, downloadingItemIds: downloadingItemIds
    )
    try Task.checkCancellation()
    let end = ContinuousClock.now
    let timing =
      "total=\(end-start) members=\(fetched-start) progress=\(summarized-fetched) downloads=\(scanned-summarized) rollup=\(end-scanned)"
    Logger(subsystem: "com.example.unifiedreader", category: "LibraryPerf").debug(
      "pagedWindowBadges [\(source.rawValue,privacy:.public) roots=\(rootItems.count) members=\(members.count)] \(timing,privacy:.public)"
    )
    return result
  }
}
