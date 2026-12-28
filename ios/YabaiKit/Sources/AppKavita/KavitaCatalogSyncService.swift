import AppCore
import CoreDatabase
import CoreModel
import DataKavita
import DataRepository
import FeatureReaderCore
import Foundation
import Synchronization

public protocol KavitaApiFactory: Sendable {
  func create(baseUrl: String) -> any KavitaApi
}

public struct ClosureKavitaApiFactory: KavitaApiFactory {
  private let factory: @Sendable (String) -> any KavitaApi
  public init(_ factory: @escaping @Sendable (String) -> any KavitaApi) { self.factory = factory }
  public func create(baseUrl: String) -> any KavitaApi { factory(baseUrl) }
}

public protocol KavitaCatalogSyncer: Sendable {
  func connect(
    request: KavitaCatalogSyncRequest,
    onSessionRenewed: @escaping @Sendable (KavitaSession) async throws -> Void
  ) async throws -> KavitaCatalogConnectionResult

  nonisolated(nonsending) func sync(
    request: KavitaCatalogSyncRequest, onProgress: (KavitaSyncProgress) -> Void,
    onSessionRenewed: @escaping @Sendable (KavitaSession) async throws -> Void
  ) async throws -> KavitaCatalogSyncResult

  nonisolated(nonsending) func fastSync(
    request: KavitaCatalogSyncRequest, onProgress: (KavitaSyncProgress) -> Void,
    onSessionRenewed: @escaping @Sendable (KavitaSession) async throws -> Void
  ) async throws -> KavitaCatalogSyncResult
}

extension KavitaCatalogSyncer {
  public func connect(request: KavitaCatalogSyncRequest) async throws
    -> KavitaCatalogConnectionResult
  {
    try await connect(request: request, onSessionRenewed: { _ in })
  }

  @discardableResult
  public nonisolated(nonsending) func sync(
    request: KavitaCatalogSyncRequest, onProgress: (KavitaSyncProgress) -> Void = { _ in },
    onSessionRenewed: @escaping @Sendable (KavitaSession) async throws -> Void = { _ in },
    _defaults: Void = ()
  ) async throws -> KavitaCatalogSyncResult {
    try await sync(request: request, onProgress: onProgress, onSessionRenewed: onSessionRenewed)
  }

  @discardableResult
  public nonisolated(nonsending) func fastSync(
    request: KavitaCatalogSyncRequest, onProgress: (KavitaSyncProgress) -> Void = { _ in },
    onSessionRenewed: @escaping @Sendable (KavitaSession) async throws -> Void = { _ in },
    _defaults: Void = ()
  ) async throws -> KavitaCatalogSyncResult {
    try await fastSync(request: request, onProgress: onProgress, onSessionRenewed: onSessionRenewed)
  }
}

public final class KavitaCatalogSyncService: KavitaCatalogSyncer {
  private let kavitaApiFactory: any KavitaApiFactory
  private let remoteCatalogWriter: any RemoteCatalogWriter
  private let readerSessionStore: (any ReaderSessionStore)?
  private let journalRepository: (any JournalRepository)?
  private let nowEpochMillis: @Sendable () -> Int64
  private let progressSyncStore: ReaderSessionProgressStoreAdapter?

  public init(
    kavitaApiFactory: any KavitaApiFactory, remoteCatalogWriter: any RemoteCatalogWriter,
    readerSessionStore: (any ReaderSessionStore)? = nil,
    journalRepository: (any JournalRepository)? = nil,
    nowEpochMillis: @escaping @Sendable () -> Int64 = currentEpochMillis
  ) {
    self.kavitaApiFactory = kavitaApiFactory
    self.remoteCatalogWriter = remoteCatalogWriter
    self.readerSessionStore = readerSessionStore
    self.journalRepository = journalRepository
    self.nowEpochMillis = nowEpochMillis
    progressSyncStore = readerSessionStore.map(ReaderSessionProgressStoreAdapter.init)
  }

  public func connect(
    request: KavitaCatalogSyncRequest,
    onSessionRenewed: @escaping @Sendable (KavitaSession) async throws -> Void
  ) async throws -> KavitaCatalogConnectionResult {
    let result = try await runWithServerAddressFailover(
      baseUrl: request.baseUrl, backupBaseUrl: request.backupBaseUrl,
      activeBaseUrl: request.activeBaseUrl
    ) { selected in
      let api = kavitaApiFactory.create(baseUrl: selected)
      let tokens = try await api.runTokensFor(request, onSessionRenewed: onSessionRenewed)
      let libraries = try await tokens.run { token, _ in
        try await api.getLibraries(accessToken: token)
      }
      return KavitaCatalogConnectionResult(
        libraryCount: libraries.count, libraries: libraries, session: tokens.sessionToSave)
    }
    return result.value.copy { $0.activeBaseUrl = result.activeBaseUrl }
  }

  public nonisolated(nonsending) func sync(
    request: KavitaCatalogSyncRequest, onProgress: (KavitaSyncProgress) -> Void,
    onSessionRenewed: @escaping @Sendable (KavitaSession) async throws -> Void
  ) async throws -> KavitaCatalogSyncResult {
    try await offCallerThread(
      request, fast: false, onProgress: onProgress, onSessionRenewed: onSessionRenewed)
  }

  public nonisolated(nonsending) func fastSync(
    request: KavitaCatalogSyncRequest, onProgress: (KavitaSyncProgress) -> Void,
    onSessionRenewed: @escaping @Sendable (KavitaSession) async throws -> Void
  ) async throws -> KavitaCatalogSyncResult {
    try await offCallerThread(
      request, fast: true, onProgress: onProgress, onSessionRenewed: onSessionRenewed)
  }

  // Only the child crosses isolation. Read its result (including any error) after the last step.
  private nonisolated(nonsending) func offCallerThread(
    _ request: KavitaCatalogSyncRequest, fast: Bool, onProgress: (KavitaSyncProgress) -> Void,
    onSessionRenewed: @escaping @Sendable (KavitaSession) async throws -> Void
  ) async throws -> KavitaCatalogSyncResult {
    let (steps, sink) = AsyncStream<KavitaSyncProgress>.makeStream()
    async let work = syncCatalog(
      request, fast: fast, sink: sink, onSessionRenewed: onSessionRenewed)
    for await step in steps { onProgress(step) }
    let result = try await work
    try Task.checkCancellation()
    return result
  }

  @concurrent
  private func syncCatalog(
    _ request: KavitaCatalogSyncRequest, fast: Bool,
    sink: AsyncStream<KavitaSyncProgress>.Continuation,
    onSessionRenewed: @escaping @Sendable (KavitaSession) async throws -> Void
  ) async throws -> KavitaCatalogSyncResult {
    defer { sink.finish() }
    try Task.checkCancellation()
    let pull = progressSyncStore?.forRemotePull()
    let report: @Sendable (KavitaSyncProgress) -> Void = { sink.yield($0) }
    let started = nowEpochMillis()
    let known = try await journalRepository.itemIdsAtStart(of: .KAVITA)
    let result = try await runWithServerAddressFailover(
      baseUrl: request.baseUrl, backupBaseUrl: request.backupBaseUrl,
      activeBaseUrl: request.activeBaseUrl
    ) { selected in
      let api = kavitaApiFactory.create(baseUrl: selected)
      report(KavitaSyncSteps.connecting)
      let tokens = try await api.runTokensFor(request, onSessionRenewed: onSessionRenewed)
      let libraries = try await tokens.run { token, _ in
        try await api.getLibraries(accessToken: token)
      }
      report(fast ? KavitaSyncSteps.checkingChanges : KavitaSyncSteps.bookList)
      let listed = try await tokens.run { token, key in
        try await api.getSeries(accessToken: token, apiKey: key)
      }
      let series = try await withKavitaSeriesMetadata(api: api, tokens: tokens, series: listed)
      if fast {
        return try await fastSyncCatalog(
          request: request, api: api, tokens: tokens, libraries: libraries, series: series,
          started: started, pull: pull, onProgress: report)
      }
      let catalog = try await fetchKavitaCatalog(
        api: api, tokens: tokens, libraries: libraries, series: series, onProgress: report)
      let outcome = try await finalizeRemoteCatalogSync(
        sourceType: .KAVITA,
        fetch: RemoteCatalogFetch(libraries: libraries, entries: catalog.entries),
        remoteCatalogWriter: remoteCatalogWriter, progressSyncStore: pull,
        nowEpochMillis: started,
        onProgress: { _, fraction in report(KavitaSyncSteps.saving(fraction)) },
        savingMessage: KavitaSyncSteps.saving(0).message,
        applyingProgressMessage: KavitaSyncSteps.saving(1).message,
        itemOf: \.item, progressOf: \.progress, missingRemoteClearsLocal: \.isExplicitUnreadReset,
        remoteClearOverridesLocal: { _ in false }, localRefinesRemote: kavitaLocalRefinesRemote,
        syncGroups: buildKavitaSeriesSyncGroups(series: series, nowEpochMillis: started)
      ) { _ in RemoteCatalogProgressPushResult<KavitaSession>(session: nil, failures: []) }
      let saved = KavitaCatalogSyncResult(
        libraryCount: outcome.libraryCount, itemCount: outcome.itemCount,
        supportedFormatCounts: outcome.supportedFormatCounts, libraries: libraries)
      return SavedCatalog(result: saved, entries: catalog.entries, api: api, tokens: tokens)
    }

    // Only unfinished uploads can fail over once the catalog has been committed.
    let saved = result.value
    var summary = saved.result
    summary.activeBaseUrl = result.activeBaseUrl
    let items = saved.entries.map(\.item)
    var tokens = saved.tokens
    var progressFailures: [any Error]?
    do {
      let uploads = try await runWithServerAddressFailover(
        baseUrl: request.baseUrl, backupBaseUrl: request.backupBaseUrl,
        activeBaseUrl: result.activeBaseUrl
      ) { selected in
        let api: any KavitaApi
        if textEquals(selected, result.activeBaseUrl) {
          api = saved.api
        } else {
          api = kavitaApiFactory.create(baseUrl: selected)
          tokens = KavitaRunTokens(
            api: api, initial: tokens.current, isNewSignIn: tokens.sessionToSave != nil,
            onRenewed: onSessionRenewed)
        }
        if progressFailures == nil {
          progressFailures = try await pushDirtyProgress(
            api: api, tokens: tokens, items: items, onProgress: report)
          if !fast || request.pullJournalDuringFastSync {
            try await pullJournalCache(
              api: api, tokens: tokens, libraries: saved.result.libraries,
              entries: saved.entries, known: known, onProgress: report)
          }
        }
        return try await pushDirtyJournalEntries(
          api: api, tokens: tokens, entries: items, onProgress: report)
      }
      summary.activeBaseUrl = uploads.activeBaseUrl
      summary.progressPushFailures = (progressFailures ?? []) + uploads.value
    } catch {
      if isCancellation(error) { throw CancellationError() }
      try Task.checkCancellation()
      summary.progressPushFailures = (progressFailures ?? []) + [error]
    }
    summary.session = tokens.sessionToSave
    return summary
  }

  private struct SavedCatalog: Sendable {
    let result: KavitaCatalogSyncResult
    let entries: [KavitaChapterCatalogEntry]
    let api: any KavitaApi
    let tokens: KavitaRunTokens
  }

  private func fastSyncCatalog(
    request: KavitaCatalogSyncRequest, api: any KavitaApi, tokens: KavitaRunTokens,
    libraries: [Library], series: [KavitaSeriesEntry], started: Int64,
    pull: ReaderSessionProgressStoreAdapter?,
    onProgress: @escaping @Sendable (KavitaSyncProgress) -> Void
  ) async throws -> SavedCatalog {
    let recent = try await fetchRecentlyUpdatedSeries(api: api, tokens: tokens)
    let existing = try await remoteCatalogWriter.getItemsForSourceType(sourceType: .KAVITA)
    let groups = try await remoteCatalogWriter.getCatalogSyncGroups(sourceType: .KAVITA)
    let changed = selectChangedKavitaSeries(
      series: series, existingSyncGroups: groups, recentlyUpdatedSeries: recent)
    let chapters = try await fetchSeriesEntries(
      api: api, tokens: tokens, series: changed, onProgress: onProgress)
    let plan = buildKavitaFastCatalogDeltaPlan(
      libraries: libraries, series: series, existingItems: existing, existingSyncGroups: groups,
      changedSeries: changed, changedEntries: chapters, recentlyUpdatedSeries: recent,
      nowEpochMillis: started)
    // Finish all requested reads before committing the delta.
    let entries = try await pullFastSyncProgressEntries(
      api: api, tokens: tokens, deltaPlan: plan,
      pullUnchangedProgress: request.pullUnchangedProgressDuringFastSync,
      onProgress: onProgress)
    onProgress(KavitaSyncSteps.saving(0))
    try await remoteCatalogWriter.applySourceCatalogDelta(
      delta: RemoteCatalogDelta(
        sourceType: .KAVITA, libraries: libraries.map { $0.toEntity() },
        upsertItems: plan.upsertItems.map { $0.toEntity(updatedAtEpochMillis: started) },
        removeItemIds: plan.removeItemIds, syncGroups: plan.syncGroups,
        removeSyncGroupIds: plan.removeSyncGroupIds))
    clearRemoteCatalogProgressItems(
      itemIds: plan.removeItemIds, progressSyncStore: progressSyncStore)
    onProgress(KavitaSyncSteps.saving(1))
    applyRemoteCatalogProgress(
      entries: entries, progressSyncStore: pull, nowEpochMillis: started,
      itemOf: \.item, progressOf: \.progress, missingRemoteClearsLocal: \.isExplicitUnreadReset,
      remoteClearOverridesLocal: { _ in false }, localRefinesRemote: kavitaLocalRefinesRemote)
    var counts = ModelOrderedMap<FormatType, Int>()
    for item in plan.currentItems { counts[item.format, default: 0] += 1 }
    let saved = KavitaCatalogSyncResult(
      libraryCount: libraries.count, itemCount: plan.currentItems.count,
      supportedFormatCounts: counts, libraries: libraries,
      catalogChangedItemIds: ModelStringSet(plan.upsertItems.map(\.id)),
      catalogRemovedItemIds: plan.removeItemIds)
    return SavedCatalog(result: saved, entries: entries, api: api, tokens: tokens)
  }

  private func pushDirtyProgress(
    api: any KavitaApi, tokens: KavitaRunTokens, items: [ReadableItem],
    onProgress: @Sendable (KavitaSyncProgress) -> Void
  ) async throws -> [any Error] {
    guard let store = readerSessionStore else { return [] }
    onProgress(KavitaSyncSteps.uploadingProgress)
    return try await pushDirtyKavitaProgress(
      api: api, tokens: tokens, items: items, readerSessionStore: store, itemsAreWholeCatalog: true)
  }

  private func pullFastSyncProgressEntries(
    api: any KavitaApi, tokens: KavitaRunTokens, deltaPlan: KavitaFastCatalogDeltaPlan,
    pullUnchangedProgress: Bool, onProgress: @escaping @Sendable (KavitaSyncProgress) -> Void
  ) async throws -> [KavitaChapterCatalogEntry] {
    let items = deltaPlan.itemsNeedingProgressPull()
    guard pullUnchangedProgress, progressSyncStore != nil || journalRepository != nil,
      !items.isEmpty
    else {
      return deltaPlan.progressEntriesForFastSync(remoteProgressEntries: [])
    }
    let counter = RequestProgress(total: items.count, steps: 24)
    onProgress(KavitaSyncSteps.readingProgress(loaded: 0, total: items.count))
    let entries = try await fetchKavitaInOrder(items, concurrency: 6) { item in
      var progress: ReadingProgress?
      if let id = item.remoteId {
        progress = try await tokens.run { token, _ in
          try await api.getProgress(accessToken: token, chapterId: id)
        }.toReadingProgress(itemId: item.id, pageCount: item.pageCount)
      }
      let entry = item.toFastSyncProgressEntry(
        progress: progress, progressWasFetched: item.remoteId != nil)
      try counter.completed {
        onProgress(KavitaSyncSteps.readingProgress(loaded: $0, total: items.count))
      }
      return entry
    }
    return deltaPlan.progressEntriesForFastSync(remoteProgressEntries: entries)
  }

  private func pushDirtyJournalEntries(
    api: any KavitaApi, tokens: KavitaRunTokens, entries: [ReadableItem],
    onProgress: @Sendable (KavitaSyncProgress) -> Void
  ) async throws -> [any Error] {
    do {
      return try await tokens.run { token, _ in
        onProgress(KavitaSyncSteps.uploadingJournal)
        return try await pushDirtyKavitaJournalEntries(
          api: api, accessToken: token, entries: entries, journalRepository: self.journalRepository,
          itemsAreWholeCatalog: true)
      }
    } catch let error where isCancellation(error) {
      throw CancellationError()
    }
  }

  private func pullJournalCache(
    api: any KavitaApi, tokens: KavitaRunTokens, libraries: [Library],
    entries: [KavitaChapterCatalogEntry], known: ModelStringSet,
    onProgress: @Sendable (KavitaSyncProgress) -> Void
  ) async throws {
    _ = try await runSuspendCatching {
      try await tokens.run { token, _ in
        onProgress(KavitaSyncSteps.readingHistory)
        try await pullKavitaJournalCache(
          api: api, accessToken: token, libraries: libraries, entries: entries,
          journalRepository: self.journalRepository, knownAtStart: known)
      }
    }
    try Task.checkCancellation()
  }

  private func fetchRecentlyUpdatedSeries(api: any KavitaApi, tokens: KavitaRunTokens)
    async throws -> [KavitaSeriesUpdateEntry]
  {
    let result = try await runSuspendCatching {
      try await tokens.run { token, _ in try await api.getRecentlyUpdatedSeries(accessToken: token)
      }
    }
    switch result {
    case .success(let updates): return updates
    case .failure(let error):
      try Task.checkCancellation()
      if error is KavitaUnauthorizedException { throw error }
      throw KavitaRecentUpdatesUnavailableException(cause: error)
    }
  }

  func fetchSeriesEntries(
    api: any KavitaApi, tokens: KavitaRunTokens, series: [KavitaSeriesEntry],
    onProgress: @escaping @Sendable (KavitaSyncProgress) -> Void
  ) async throws -> [KavitaChapterCatalogEntry] {
    try Task.checkCancellation()
    guard !series.isEmpty else { return [] }
    let counter = RequestProgress(total: series.count, steps: 100)
    onProgress(KavitaSyncSteps.bookDetails(loaded: 0, total: series.count))
    return try await fetchSeriesEntriesWithProgress(
      sourceLabel: "Kavita", series: series, onProgress: { _, _ in }, detailRequestConcurrency: 1
    ) { entry in
      let details = try await tokens.run { token, _ in
        try await api.getSeriesDetail(accessToken: token, series: entry)
      }
      try counter.completed {
        onProgress(KavitaSyncSteps.bookDetails(loaded: $0, total: series.count))
      }
      return details
    }
  }
}

private final class RequestProgress: Sendable {
  private let reporting = Mutex<Void>(())
  private let completedCount = Atomic<Int>(0)
  private let reported = Atomic<Int>(0)
  private let total: Int
  private let steps: Int

  init(total: Int, steps: Int) {
    self.total = total
    self.steps = steps
  }

  // Count and enqueue together so concurrent completions cannot move the bar backwards.
  func completed(_ report: (Int) -> Void) throws {
    try reporting.withLock { _ in
      let count = completedCount.wrappingAdd(1, ordering: .sequentiallyConsistent).newValue
      if try shouldReportSeriesProgress(
        completed: count, total: total, reportedSeriesCount: reported, progressSteps: steps)
      {
        report(count)
      }
    }
  }
}

extension KavitaApi {
  fileprivate func runTokensFor(
    _ request: KavitaCatalogSyncRequest,
    onSessionRenewed: @escaping @Sendable (KavitaSession) async throws -> Void
  ) async throws -> KavitaRunTokens {
    if let password = nonblank(request.password) {
      return try await KavitaRunTokens(
        api: self, initial: login(username: request.username, password: password),
        isNewSignIn: true, onRenewed: onSessionRenewed)
    }
    guard let access = request.accessToken else {
      throw KavitaError("Kavita needs a password or a saved sign-in.")
    }
    let tokens = KavitaRunTokens(
      api: self,
      initial: KavitaSession(
        accessToken: access, refreshToken: request.refreshToken, apiKey: request.apiKey),
      onRenewed: onSessionRenewed)
    try await tokens.renewIfAging()
    return tokens
  }
}

private struct KavitaRecentUpdatesUnavailableException: LocalizedError, CustomNSError {
  let cause: any Error
  var errorDescription: String? {
    "Kavita fast sync needs recent update markers. Run Sync Kavita for a full resync, then try Fast Sync again."
  }
  var errorUserInfo: [String: Any] {
    [NSLocalizedDescriptionKey: errorDescription ?? "", NSUnderlyingErrorKey: cause]
  }
}

public struct KavitaCatalogSyncRequest: SourceSyncRequest, Hashable, ModelCopying {
  public var displayName: String
  public var baseUrl: String
  public var backupBaseUrl: String?
  public var activeBaseUrl: String?
  public var username: String
  public var password: String?
  public var accessToken: String?
  public var refreshToken: String?
  public var apiKey: String?
  public var pullUnchangedProgressDuringFastSync: Bool
  public var pullJournalDuringFastSync: Bool

  public init(
    displayName: String, baseUrl: String, backupBaseUrl: String? = nil,
    activeBaseUrl: String? = nil,
    username: String, password: String? = nil, accessToken: String? = nil,
    refreshToken: String? = nil,
    apiKey: String? = nil, pullUnchangedProgressDuringFastSync: Bool = false,
    pullJournalDuringFastSync: Bool = false
  ) {
    self.displayName = displayName
    self.baseUrl = baseUrl
    self.backupBaseUrl = backupBaseUrl
    self.activeBaseUrl = activeBaseUrl
    self.username = username
    self.password = password
    self.accessToken = accessToken
    self.refreshToken = refreshToken
    self.apiKey = apiKey
    self.pullUnchangedProgressDuringFastSync = pullUnchangedProgressDuringFastSync
    self.pullJournalDuringFastSync = pullJournalDuringFastSync
  }

  private var fields: [[UInt16]?] {
    [
      displayName, baseUrl, backupBaseUrl, activeBaseUrl, username, password, accessToken,
      refreshToken, apiKey,
    ]
    .map { $0.map(textKey) }
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.fields == rhs.fields
      && lhs.pullUnchangedProgressDuringFastSync == rhs.pullUnchangedProgressDuringFastSync
      && lhs.pullJournalDuringFastSync == rhs.pullJournalDuringFastSync
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(fields)
    hasher.combine(pullUnchangedProgressDuringFastSync)
    hasher.combine(pullJournalDuringFastSync)
  }
}

public struct KavitaCatalogConnectionResult: Hashable, Sendable, ModelCopying {
  public var libraryCount: Int
  public var libraries: [Library]
  public var session: KavitaSession?
  public var activeBaseUrl: String?

  public init(
    libraryCount: Int, libraries: [Library] = [], session: KavitaSession? = nil,
    activeBaseUrl: String? = nil
  ) {
    self.libraryCount = libraryCount
    self.libraries = libraries
    self.session = session
    self.activeBaseUrl = activeBaseUrl
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.libraryCount == rhs.libraryCount && lhs.libraries == rhs.libraries
      && lhs.session == rhs.session
      && lhs.activeBaseUrl.map(textKey) == rhs.activeBaseUrl.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(libraryCount)
    hasher.combine(libraries)
    hasher.combine(session)
    hasher.combine(activeBaseUrl.map(textKey))
  }
}

public struct KavitaSyncProgress: Hashable, Sendable, ModelCopying {
  public var message: String
  public var fraction: Float?
  public init(message: String, fraction: Float?) {
    self.message = message
    self.fraction = fraction
  }
  private var identity: SourceSyncProgress {
    SourceSyncProgress(message: message, fraction: fraction)
  }
  public static func == (lhs: Self, rhs: Self) -> Bool { lhs.identity == rhs.identity }
  public func hash(into hasher: inout Hasher) { hasher.combine(identity) }
}

public struct KavitaCatalogSyncResult: Hashable, Sendable, ModelCopying {
  public var libraryCount: Int
  public var itemCount: Int
  public var supportedFormatCounts: ModelOrderedMap<FormatType, Int>
  public var libraries: [Library]
  public var activeBaseUrl: String?
  // Retain the repository's error occurrence identity across copies.
  private var push: RemoteCatalogProgressPushResult<KavitaSession>
  public var session: KavitaSession? {
    get { push.session }
    set { push.session = newValue }
  }
  public var progressPushFailures: [any Error] {
    get { push.failures }
    set { push.failures = newValue }
  }
  public var catalogChangedItemIds: ModelStringSet
  public var catalogRemovedItemIds: ModelStringSet
  var hasCatalogChanges: Bool { !catalogChangedItemIds.isEmpty || !catalogRemovedItemIds.isEmpty }

  public init(
    libraryCount: Int, itemCount: Int, supportedFormatCounts: ModelOrderedMap<FormatType, Int>,
    libraries: [Library] = [], session: KavitaSession? = nil, activeBaseUrl: String? = nil,
    progressPushFailures: [any Error] = [], catalogChangedItemIds: ModelStringSet = [],
    catalogRemovedItemIds: ModelStringSet = []
  ) {
    self.libraryCount = libraryCount
    self.itemCount = itemCount
    self.supportedFormatCounts = supportedFormatCounts
    self.libraries = libraries
    self.activeBaseUrl = activeBaseUrl
    self.push = RemoteCatalogProgressPushResult(session: session, failures: progressPushFailures)
    self.catalogChangedItemIds = catalogChangedItemIds
    self.catalogRemovedItemIds = catalogRemovedItemIds
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.libraryCount == rhs.libraryCount && lhs.itemCount == rhs.itemCount
      && lhs.supportedFormatCounts == rhs.supportedFormatCounts && lhs.libraries == rhs.libraries
      && lhs.activeBaseUrl.map(textKey) == rhs.activeBaseUrl.map(textKey)
      && lhs.push == rhs.push && lhs.catalogChangedItemIds == rhs.catalogChangedItemIds
      && lhs.catalogRemovedItemIds == rhs.catalogRemovedItemIds
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(libraryCount)
    hasher.combine(itemCount)
    hasher.combine(supportedFormatCounts)
    hasher.combine(libraries)
    hasher.combine(activeBaseUrl.map(textKey))
    hasher.combine(push)
    hasher.combine(catalogChangedItemIds)
    hasher.combine(catalogRemovedItemIds)
  }
}
