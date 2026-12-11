import CoreModel
import DataRepository
import Synchronization
import Testing

struct RemoteCatalogSyncSupportTest {
  @Test(
    "finalize remote catalog sync clears stale items applies remote progress and pushes dirty progress"
  )
  func finalizeRemoteCatalogSyncClearsStaleItemsAppliesRemoteProgressAndPushesDirtyProgress()
    async throws
  {
    let incoming = remoteItem("issue-1")
    let stale = remoteItem("issue-stale")
    let writer = RecordingCatalogWriter(existingItems: [stale])
    let store = TestProgressSyncStore()
    store.saveProgress(
      item: stale, locator: ProgressSyncLocator(locatorType: .PAGE, page: 2), syncState: .CLEAN,
      pageCount: stale.pageCount, updatedAtEpochMillis: 50)
    store.saveProgress(
      item: incoming, locator: ProgressSyncLocator(locatorType: .PERCENT, percent: 0.2),
      syncState: .CLEAN,
      pageCount: incoming.pageCount, updatedAtEpochMillis: 100)
    var messages: [String] = []
    var pushed: [ReadableItem] = []
    let outcome = try await finalizeRemoteCatalogSync(
      sourceType: .KAVITA,
      fetch: RemoteCatalogFetch(
        libraries: [remoteLibrary("lib-1")],
        entries: [
          TestRemoteEntry(
            item: incoming,
            progress: ReadingProgress(
              itemId: incoming.id, locatorType: .PERCENT, percent: 0.8, updatedAtEpochMillis: 200))
        ]),
      remoteCatalogWriter: writer, progressSyncStore: store, nowEpochMillis: 999,
      onProgress: { message, _ in messages.append(message) },
      savingMessage: "Saving remote catalog...",
      applyingProgressMessage: "Applying remote progress...", itemOf: { $0.item },
      progressOf: { $0.progress }
    ) { items in
      pushed = items
      return RemoteCatalogProgressPushResult(session: "refreshed-session", failures: [])
    }
    #expect(writer.state.value.replacedSourceType == .KAVITA)
    #expect(messages == ["Saving remote catalog...", "Applying remote progress..."])
    #expect(pushed.map(\.id) == [incoming.id])
    #expect(store.getProgress(item: stale) == nil)
    #expect(store.getProgress(item: incoming)?.percent == 0.8)
    #expect(store.getProgress(item: incoming)?.syncState == .CLEAN)
    #expect(store.getProgress(item: incoming)?.updatedAtEpochMillis == 200)
    #expect(store.state.value.savedPageCounts[incoming.id] == .some(incoming.pageCount))
    #expect(outcome.libraryCount == 1)
    #expect(outcome.itemCount == 1)
    #expect(outcome.supportedFormatCounts == [.CBZ: 1])
    #expect(outcome.session == "refreshed-session")
    #expect(outcome.progressPushFailures.isEmpty)
  }
  @Test("finalize remote catalog sync propagates missing remote clear rules")
  func finalizeRemoteCatalogSyncPropagatesMissingRemoteClearRules() async throws {
    let clean = remoteItem("issue-clean")
    let dirty = remoteItem("issue-dirty")
    let store = TestProgressSyncStore()
    store.saveProgress(
      item: clean, locator: ProgressSyncLocator(locatorType: .PAGE, page: 4), syncState: .CLEAN,
      pageCount: clean.pageCount, updatedAtEpochMillis: 100)
    store.saveProgress(
      item: dirty, locator: ProgressSyncLocator(locatorType: .PAGE, page: 7), syncState: .DIRTY,
      pageCount: dirty.pageCount, updatedAtEpochMillis: 150)
    let _: RemoteCatalogSyncOutcome<Void> = try await finalizeRemoteCatalogSync(
      sourceType: .KAVITA,
      fetch: RemoteCatalogFetch(
        libraries: [remoteLibrary("lib-1")],
        entries: [
          TestRemoteEntry(item: clean, progress: nil, missingRemoteClearsLocal: true),
          TestRemoteEntry(
            item: dirty, progress: nil, missingRemoteClearsLocal: true,
            remoteClearOverridesLocal: false),
        ]),
      remoteCatalogWriter: RecordingCatalogWriter(), progressSyncStore: store, nowEpochMillis: 999,
      onProgress: { _, _ in }, savingMessage: "Saving remote catalog...",
      applyingProgressMessage: "Applying remote progress...",
      itemOf: { $0.item }, progressOf: { $0.progress },
      missingRemoteClearsLocal: { $0.missingRemoteClearsLocal },
      remoteClearOverridesLocal: { $0.remoteClearOverridesLocal }
    ) { _ in RemoteCatalogProgressPushResult(session: nil, failures: []) }
    #expect(store.getProgress(item: clean) == nil)
    #expect(store.getProgress(item: dirty)?.syncState == .DIRTY)
  }
  @Test("fetch series entries with progress flattens results and reports progress")
  func fetchSeriesEntriesWithProgressFlattensResultsAndReportsProgress() async throws {
    let messages = Recorder<[String]>([])
    let entries = try await fetchSeriesEntriesWithProgress(
      sourceLabel: "Kavita", series: ["one", "two", "three"],
      onProgress: { message, _ in messages.update { $0.append(message) } },
      detailRequestConcurrency: 1, progressSteps: 2
    ) { ["\($0)-a", "\($0)-b"] }
    #expect(entries == ["one-a", "one-b", "two-a", "two-b", "three-a", "three-b"])
    #expect(messages.value.first == "Loading Kavita series 0/3...")
    #expect(messages.value.contains { $0.hasPrefix("Loading Kavita series 3/3") })
  }
  @Test("fetch series entries with progress reports empty source")
  func fetchSeriesEntriesWithProgressReportsEmptySource() async throws {
    let messages = Recorder<[String]>([])
    let entries: [String] = try await fetchSeriesEntriesWithProgress(
      sourceLabel: "Kavita", series: [String](),
      onProgress: { message, _ in messages.update { $0.append(message) } }
    ) { _ in throw TestError("Unexpected") }
    #expect(entries.isEmpty)
    #expect(messages.value == ["No Kavita series to import."])
  }
  @Test("should report series progress emits first threshold and final updates")
  func shouldReportSeriesProgressEmitsFirstThresholdAndFinalUpdates() throws {
    let reported = Atomic<Int>(0)
    #expect(
      try shouldReportSeriesProgress(
        completed: 1, total: 10, reportedSeriesCount: reported, progressSteps: 5))
    #expect(reported.load(ordering: .sequentiallyConsistent) == 1)
    #expect(
      try !shouldReportSeriesProgress(
        completed: 2, total: 10, reportedSeriesCount: reported, progressSteps: 5))
    #expect(
      try shouldReportSeriesProgress(
        completed: 3, total: 10, reportedSeriesCount: reported, progressSteps: 5))
    #expect(
      try shouldReportSeriesProgress(
        completed: 10, total: 10, reportedSeriesCount: reported, progressSteps: 5))
    #expect(reported.load(ordering: .sequentiallyConsistent) == 10)
  }
}
struct TestRemoteEntry: Sendable {
  var item: ReadableItem
  var progress: ReadingProgress?
  var missingRemoteClearsLocal = false
  var remoteClearOverridesLocal = false
}
func remoteLibrary(_ id: String) -> Library {
  Library(
    id: SourceType.KAVITA.remoteLibraryId(id), sourceType: .KAVITA, title: "Library \(id)",
    remoteId: id)
}
func remoteItem(_ id: String, format: FormatType = .CBZ) -> ReadableItem {
  ReadableItem(
    id: SourceType.KAVITA.remoteItemId(id), sourceType: .KAVITA,
    libraryId: SourceType.KAVITA.remoteLibraryId("lib-1"), remoteId: id, title: "Issue \(id)",
    format: format, pageCount: 24)
}
