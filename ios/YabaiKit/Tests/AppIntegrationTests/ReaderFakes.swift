import AppCore
import CoreCommon
import CoreModel
import DataRepository
import FeatureReaderComics
import FeatureReaderCore
import FeatureReaderPreferences
import Synchronization

final class FakeComicPageSourceCacheController: ComicPageSourceCacheController {
  private let cleared = CurrentValueFlow<[SourceType]>([])
  private let trims = CurrentValueFlow<[ReaderMemoryTrimRequest]>([])
  private let count = CurrentValueFlow(0)
  var clearedSourceTypes: [SourceType] { cleared.value }
  var trimRequests: [ReaderMemoryTrimRequest] { trims.value }
  var clearReaderMemoryCachesCalls: Int { count.value }
  func clearSourcePageCache(sourceType: SourceType) { cleared.update { $0.append(sourceType) } }
  func clearReaderMemoryCaches() async throws { count.update { $0 += 1 } }
  func trimReaderMemoryCaches(request: ReaderMemoryTrimRequest) async throws {
    trims.update { $0.append(request) }
    if request.mode == .ClearAll { try await clearReaderMemoryCaches() }
  }
}

struct FakeComicPageSource: ComicPageSource {
  private let counts: ModelStringMap<Int>
  init(pageCounts: ModelStringMap<Int> = [:]) {
    precondition(pageCounts.values.allSatisfy { $0 >= 0 }, "Negative comic page count")
    counts = pageCounts
  }
  func getPages(item: ReadableItem) -> [ComicPageSpec] {
    (0..<(counts[item.id] ?? 0)).map {
      .init(id: "\(item.id)-\($0)", pageIndex: $0, contentDescription: "\(item.title) page \($0 + 1)")
    }
  }
  func loadPageImage(item: ReadableItem, page: ComicPageSpec, priority: ComicPageLoadPriority)
    async throws -> ComicPageLoadResult { .failure("Not needed for AppViewModel tests.") }
}

struct FakeComicReaderProgressStore: ComicReaderProgressStore {
  let isHydratedFlow = CurrentValueFlow(true)
  let savedPagesFlow = CurrentValueFlow<ModelStringMap<Int>>([:])
  func loadPage(item: ReadableItem) -> Int? { savedPagesFlow.value[item.id] }
  func savePage(item: ReadableItem, pageIndex: Int, pageCount: Int, isFinished: Bool) {
    savedPagesFlow.update { $0[item.id] = min(max(0, pageIndex), max(1, pageCount) - 1) }
  }
}

struct FakeComicReaderPreferencesStore: ComicReaderPreferencesStore {
  let isHydratedFlow = CurrentValueFlow(true)
  let savedPreferencesFlow = CurrentValueFlow<ModelStringMap<ComicReaderPreferencesSnapshot>>([:])
}

final class FakeReaderSessionStore: ReaderSessionStore, ReaderSessionHydrator {
  let isHydratedFlow = CurrentValueFlow(true)
  let progressByItemIdFlow: CurrentValueFlow<ModelStringMap<ReaderProgressSnapshot>>
  let sessionByItemIdFlow: CurrentValueFlow<ModelStringMap<ReaderSessionSnapshot>>
  private let flushes = CurrentValueFlow(0)
  private let requests = CurrentValueFlow(0)
  var flushPendingWritesCalls: Int { flushes.value }
  var requestFlushPendingWritesCalls: Int { requests.value }

  init(initialProgress: ModelStringMap<ReaderProgressSnapshot> = [:],
       initialSessions: ModelStringMap<ReaderSessionSnapshot> = [:]) {
    progressByItemIdFlow = .init(initialProgress)
    sessionByItemIdFlow = .init(initialSessions)
  }
  func hydrate() async throws {}
  func flushPendingWrites() async throws { flushes.update { $0 += 1 } }
  func requestFlushPendingWrites() { requests.update { $0 += 1 } }
  func getProgress(item: ReadableItem) -> ReaderProgressSnapshot? { progressByItemIdFlow.value[item.id] }
  func getSession(item: ReadableItem) -> ReaderSessionSnapshot? { sessionByItemIdFlow.value[item.id] }
  func saveProgress(
    item: ReadableItem, locator: ReaderLocator, isFinished: Bool, isExplicitUnreadReset: Bool,
    syncState: SyncState, pageCount: Int?, updatedAtEpochMillis: Int64
  ) {
    seedProgress(.init(itemId: item.id, locatorType: locator.locatorType, page: locator.page,
                       cfi: locator.cfi, percent: locator.percent, isFinished: isFinished,
                       isExplicitUnreadReset: isExplicitUnreadReset, syncState: syncState,
                       updatedAtEpochMillis: updatedAtEpochMillis))
    if let pageCount { updateSession(item: item, pageCount: pageCount) }
  }
  func replaceProgressIfCurrent(expected: ReaderProgressSnapshot, replacement: ReaderProgressSnapshot?)
    async throws -> Bool {
    var replaced = false
    progressByItemIdFlow.update {
      guard $0[expected.itemId] == expected else { return }
      $0[expected.itemId] = replacement
      replaced = true
    }
    return replaced
  }
  func updateSession(itemId: String, pageCount: Int?, preferences: ModelStringMap<String>) {
    sessionByItemIdFlow.update { sessions in
      var current = sessions[itemId] ?? .init(itemId: itemId)
      if let pageCount { current.pageCount = pageCount }
      for (key, value) in preferences { current.preferences[key] = value }
      sessions[itemId] = current
    }
  }
  func clearProgress(itemId: String) { progressByItemIdFlow.update { $0[itemId] = nil } }
  func clearItem(itemId: String) {
    clearProgress(itemId: itemId)
    sessionByItemIdFlow.update { $0[itemId] = nil }
  }
  func restoreItem(itemId: String) {}
  func seedProgress(_ snapshot: ReaderProgressSnapshot) { progressByItemIdFlow.update { $0[snapshot.itemId] = snapshot } }
  func seedSession(_ snapshot: ReaderSessionSnapshot) { sessionByItemIdFlow.update { $0[snapshot.itemId] = snapshot } }
}

extension ReadableItem {
  func toJournalItemRef() -> JournalItemRef {
    .init(itemId: id, sourceType: sourceType, libraryId: libraryId, itemTitle: title, coverUrl: coverUrl,
          itemKind: kind, format: format)
  }
}

struct FakeJournalRepository: JournalRepository {
  private let snapshot = CurrentValueFlow(JournalSnapshot())
  func observeSnapshot() -> ModelFlow<JournalSnapshot> { snapshot.flow }
  func recordReaderProgress(input: JournalProgressInput) async throws {}
  func saveJournalEntry(item: ReadableItem, rating: Int?, reviewText: String) async throws {
    try await saveJournalEntry(item: item.toJournalItemRef(), rating: rating, reviewText: reviewText)
  }
  func saveJournalEntry(item: JournalItemRef, rating: Int?, reviewText: String) async throws {
    let now = currentEpochMillis()
    let review = trimmed(reviewText)
    snapshot.update { state in
      let existing = state.entryByItemId[item.itemId]
      let entry = ItemJournalEntry(
        itemId: item.itemId, sourceType: item.sourceType, libraryId: item.libraryId,
        itemTitle: item.displayTitle, coverUrl: item.coverUrl, itemKind: item.itemKind, format: item.format,
        rating: rating, reviewText: review, reviewedAtEpochMillis: review.isEmpty ? nil : now,
        updatedAtEpochMillis: now, remoteEntryId: existing?.remoteEntryId,
        remoteReviewNoteId: existing?.remoteReviewNoteId, remoteUpdatedAtEpochMillis: existing?.remoteUpdatedAtEpochMillis,
        syncState: item.sourceType == .LOCAL ? .CLEAN : .DIRTY)
      state.entries = state.entries.filter { !textEquals($0.itemId, item.itemId) } + [entry]
    }
  }
  func deleteItemJournal(itemId: String) async throws {
    snapshot.update { $0.entries.removeAll { textEquals($0.itemId, itemId) } }
  }
}
final class FakeComicReaderModePreferencesStore: ComicReaderModePreferencesStore {
  let isHydratedFlow = CurrentValueFlow(true)
  let preferencesFlow = CurrentValueFlow(ComicReaderModePreferences())
  func setLibraryMode(libraryId: String, mode: ComicReaderMode) async throws {
    preferencesFlow.update { $0.libraryModesById[libraryId] = mode }
  }
  func setSeriesModeOverride(seriesKey: String, mode: ComicReaderMode?) async throws {
    preferencesFlow.update { $0.seriesModesByKey[seriesKey] = mode }
  }
}

final class FakeComicReadingDirectionPreferencesStore: ComicReadingDirectionPreferencesStore {
  let isHydratedFlow = CurrentValueFlow(true)
  let preferencesFlow = CurrentValueFlow(ComicReadingDirectionPreferences())
  func setLibraryDirection(libraryId: String, direction: ComicReadingDirection) async throws {
    preferencesFlow.update { $0.libraryDirectionsById[libraryId] = direction }
  }
  func setSeriesDirectionOverride(seriesKey: String, direction: ComicReadingDirection?) async throws {
    preferencesFlow.update { $0.seriesDirectionsByKey[seriesKey] = direction }
  }
}
