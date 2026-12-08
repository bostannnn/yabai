import CoreDatabase
import CoreModel
import DataStump
import Foundation
import Testing

@testable import DataRepository

struct RepositoryCatalogTests {
  @Test(
    "refresh compares full rows, preserves insert and removal order, and uses last stored duplicate"
  )
  func refreshRowComparisonAndOrder() throws {
    let libraries = ["z", "a", "A", "10", "2"].map { id in refreshLibrary().copy { $0.id = id } }
    let old = [book("z"), book("a"), book("z").copy { $0.title = "last z" }, book("keep")]
    let same = planRemoteCatalogRefresh(
      sourceType: .GRIMMORY,
      libraries: libraries.reversed().map { $0.toEntity() },
      items: [old[2], old[1], old[3]].map { $0.toEntity(updatedAtEpochMillis: 999) },
      stored: StoredRemoteCatalog(
        libraries: libraries.map { $0.toEntity() },
        items: old.map { $0.toEntity(updatedAtEpochMillis: 100) }))
    #expect(same == nil)
    let incoming = [
      book("new-Z"),
      book("keep").copy {
        $0.description = String(repeating: "A long description. ", count: 59) + "different ending"
      }, book("new-A"),
    ]
    let delta = try #require(
      planRemoteCatalogRefresh(
        sourceType: .GRIMMORY,
        libraries: libraries.map { $0.toEntity() },
        items: incoming.map { $0.toEntity(updatedAtEpochMillis: 999) },
        stored: StoredRemoteCatalog(
          libraries: libraries.map { $0.toEntity() },
          items: old.map { $0.toEntity(updatedAtEpochMillis: 100) })))
    #expect(delta.upsertItems.map(\.id) == incoming.map(\.id))
    #expect(Array(delta.removeItemIds) == [book("z").id, book("a").id])
    #expect(delta.libraries.map(\.id) == ["z", "a", "A", "10", "2"])
    #expect(delta.syncGroups.isEmpty)
    #expect(delta.removeSyncGroupIds.isEmpty)
    let caseChanged = book("keep").copy { $0.title = "book keep" }
    #expect(
      planRemoteCatalogRefresh(
        sourceType: .GRIMMORY, libraries: [refreshLibrary().toEntity()],
        items: [caseChanged.toEntity(updatedAtEpochMillis: 100)],
        stored: storedCatalog([book("keep")], 100))?.upsertItems.count == 1)
    #expect(["z", "a", "A", "10", "2"].sorted(by: textLess) == ["10", "2", "A", "a", "z"])
  }

  @Test("refresh keys and value types preserve literal string identity")
  func literalIdentityAndValueTypes() throws {
    // One focused guard against accidentally replacing the existing literal-keyed helpers.
    let composed = book("é")
    let decomposed = book("e\u{301}")
    let delta = try #require(
      planRemoteCatalogRefresh(
        sourceType: .GRIMMORY,
        libraries: [refreshLibrary().toEntity()],
        items: [decomposed.toEntity(updatedAtEpochMillis: 1)],
        stored: storedCatalog([composed], 1)))
    #expect(delta.upsertItems == [decomposed.toEntity(updatedAtEpochMillis: 1)])
    #expect(delta.removeItemIds == [composed.id])
    let group = RemoteCatalogSyncGroup(groupId: "é", libraryId: "lib", fingerprint: "fingerprint")
    #expect(group != group.copy { $0.groupId = "e\u{301}" })
    #expect(group != group.copy { $0.libraryId = nil })
    #expect(group != group.copy { $0.fingerprint = "other" })
    #expect(Set([group, group]).count == 1)
    let warning = StumpPartialCatalogWarning(
      failedSeriesCount: 1, incompleteSeriesCount: 2, preservedItemCount: 3,
      firstFailureMessage: "é", firstGraphQlMessage: "graphql")
    #expect(warning.affectedSeriesCount == 3)
    #expect(warning != warning.copy { $0.firstFailureMessage = "e\u{301}" })
    #expect(Set([warning, warning]).count == 1)
    #expect(Set([delta, delta]).count == 1)
    #expect(
      Set([
        StoredRemoteCatalog(libraries: [], items: []),
        StoredRemoteCatalog(libraries: [], items: []),
      ]).count == 1)
    #expect(
      RemoteSyncCapability(sourceType: .STUMP, supportedArtifacts: [.PROGRESS]).supports(
        artifact: .PROGRESS))
    #expect(
      !RemoteSyncCapability(sourceType: .STUMP, supportedArtifacts: []).supports(
        artifact: .PROGRESS))
    #expect(
      RemoteArtifactFlushRequest(items: []).artifacts
        == ModelOrderedSet(RemoteSyncArtifact.allCases))
    let failure = SourceProgressSyncFailure(sourceType: .STUMP, throwable: TestError("error"))
    #expect(failure == failure.copy { _ in })
    #expect(Set([failure, failure]).count == 1)
    let classError = NSError(domain: "test", code: 1)
    #expect(
      SourceProgressSyncFailure(sourceType: .STUMP, throwable: classError)
        == SourceProgressSyncFailure(sourceType: .STUMP, throwable: classError))
    let fetch = RemoteCatalogFetch(libraries: [refreshLibrary()], entries: [book("1")])
    #expect(Set([fetch, fetch]).count == 1)
    let partial = StumpPartialCatalogFetchResult(
      fetch: RemoteCatalogFetch(libraries: [], entries: []))
    #expect(partial.warning == nil)
    #expect(Set([partial, partial]).count == 1)
    let push = RemoteCatalogProgressPushResult(session: "session", failures: [TestError("error")])
    #expect(Set([push, push]).count == 1)
    let outcome = RemoteCatalogSyncOutcome(
      libraryCount: 0, itemCount: 0, supportedFormatCounts: [:],
      session: "session", progressPushFailures: [TestError("error")])
    #expect(outcome.hasCatalogChanges)
    #expect(Set([outcome, outcome]).count == 1)
  }

  @Test(
    "finalize forwards sync groups and format order and clears stale duplicates before replacement")
  func finalizeFullOrdering() async throws {
    let stale = [book("z"), book("a"), book("z")]
    let incoming = [
      book("pdf").copy { $0.format = .PDF }, book("epub"), book("pdf2").copy { $0.format = .PDF },
    ]
    let store = TestProgressSyncStore(initial: stale.map { progress($0.id, .CLEAN) })
    let writer = RecordingCatalogWriter(existingItems: stale)
    let group = RemoteCatalogSyncGroupEntity(
      sourceType: "GRIMMORY", groupId: "group", libraryId: "books", fingerprint: "fp",
      updatedAtEpochMillis: 999)
    var reports: [Float] = []
    let outcome = try await finalizeRemoteCatalogSync(
      sourceType: .GRIMMORY,
      fetch: RemoteCatalogFetch(libraries: [refreshLibrary()], entries: incoming),
      remoteCatalogWriter: writer,
      progressSyncStore: store, nowEpochMillis: 999,
      onProgress: { message, fraction in
        reports.append(fraction)
        #expect(store.state.value.clears == [book("z").id, book("a").id])
        #expect(writer.state.value.replaceCalls == (message == "saving" ? 0 : 1))
      }, savingMessage: "saving", applyingProgressMessage: "applying", itemOf: { $0 },
      progressOf: { _ in nil }, syncGroups: [group]
    ) { items in
      #expect(items == incoming)
      return RemoteCatalogProgressPushResult(session: 17, failures: [TestError("push")])
    }
    #expect(reports == [0.92, 0.97])
    #expect(outcome.supportedFormatCounts.keys == [.PDF, .EPUB])
    #expect(outcome.supportedFormatCounts.values == [2, 1])
    #expect(outcome.session == 17)
    #expect(outcome.progressPushFailures.map { $0 as? TestError } == [TestError("push")])
    #expect(writer.state.value.groups == [group])
    #expect(writer.state.value.items == incoming.map { $0.toEntity(updatedAtEpochMillis: 999) })
    #expect(writer.state.value.libraries == [refreshLibrary().toEntity()])
  }

  @Test("delta finalize clears removed items after write and passes refinement predicate")
  func finalizeDeltaOrderingAndRefinement() async throws {
    let incoming = book("keep")
    let removed = book("removed")
    let writer = RecordingCatalogWriter(stored: storedCatalog([incoming, removed], 1))
    let local = progress(incoming.id, .CLEAN)
    let store = TestProgressSyncStore(initial: [local, progress(removed.id, .CLEAN)])
    let outcome: RemoteCatalogSyncOutcome<Void> = try await finalizeRemoteCatalogSync(
      sourceType: .GRIMMORY,
      fetch: RemoteCatalogFetch(libraries: [refreshLibrary()], entries: [incoming]),
      remoteCatalogWriter: writer,
      progressSyncStore: store, nowEpochMillis: 999,
      onProgress: { message, _ in
        if message == "saving" {
          #expect(store.state.value.clears.isEmpty)
          #expect(writer.state.value.deltas.isEmpty)
        } else {
          #expect(store.state.value.clears == [removed.id])
          #expect(writer.state.value.deltas.count == 1)
        }
      }, savingMessage: "saving", applyingProgressMessage: "applying", itemOf: { $0 },
      progressOf: {
        ReadingProgress(itemId: $0.id, locatorType: .PAGE, page: 10, updatedAtEpochMillis: 5000)
      },
      localRefinesRemote: { actual, remote in
        #expect(actual == local)
        #expect(remote?.page == 10)
        return true
      },
      writeOnlyChanges: true
    ) { _ in RemoteCatalogProgressPushResult(session: nil, failures: []) }
    #expect(outcome.hasCatalogChanges)
    #expect(store.getProgress(item: incoming) == local)
    #expect(writer.state.value.itemReads.isEmpty)
    clearRemoteCatalogProgressItems(itemIds: ["nothing"], progressSyncStore: nil)
    applyRemoteCatalogProgress(
      entries: [incoming], progressSyncStore: nil, nowEpochMillis: 1,
      itemOf: { _ in
        Issue.record("must not evaluate mapping without store")
        return incoming
      }, progressOf: { _ in nil },
      missingRemoteClearsLocal: { _ in false }, remoteClearOverridesLocal: { _ in false })
  }

  @Test("writer protocol defaults and overrides dynamically dispatch")
  func writerDefaults() async throws {
    let concrete = DefaultWriter()
    let writer: any RemoteCatalogWriter = concrete
    #expect(try await writer.getStoredSourceCatalog(sourceType: .STUMP) == nil)
    #expect(try await writer.getCatalogSyncGroups(sourceType: .STUMP) == [])
    try await writer.replaceSourceCatalog(sourceType: .STUMP, libraries: [], items: [])
    #expect(concrete.calls.value == 1)
    let override: any RemoteCatalogWriter = GroupWriter()
    #expect(
      try await override.getCatalogSyncGroups(sourceType: .STUMP) == [
        RemoteCatalogSyncGroup(groupId: "group", libraryId: nil, fingerprint: "fp")
      ])
  }

  @Test("finalize propagates writer and push errors including cancellation")
  func finalizeFailures() async throws {
    for writerFails in [true, false] {
      let writer = RecordingCatalogWriter(error: writerFails ? CancellationError() : nil)
      await #expect(throws: CancellationError.self) {
        let _: RemoteCatalogSyncOutcome<Void> = try await finalizeRemoteCatalogSync(
          sourceType: .GRIMMORY,
          fetch: RemoteCatalogFetch(libraries: [], entries: [book("1")]),
          remoteCatalogWriter: writer,
          progressSyncStore: nil, nowEpochMillis: 1, onProgress: { _, _ in },
          savingMessage: "saving",
          applyingProgressMessage: "applying", itemOf: { $0 }, progressOf: { _ in nil },
          writeOnlyChanges: writerFails
        ) { _ in throw CancellationError() }
      }
      #expect(writer.state.value.replaceCalls == (writerFails ? 0 : 1))
    }
  }

  @Test("Stump empty and complete fetches skip cache reads and preserve complete resets")
  func stumpEmptyAndComplete() async throws {
    let calls = Recorder<[String]>([])
    let writer = RecordingCatalogWriter()
    let reports = Recorder<[(String, Float)]>([])
    let api = PartialFetchApi(
      series: { library in
        calls.update { $0.append(library) }
        return []
      },
      detail: { _ in throw TestError("Unexpected") })
    let libraries = [
      stumpLibrary("2"), stumpLibrary("skip").copy { $0.remoteId = nil }, stumpLibrary("1"),
    ]
    let empty = try await fetchStumpCatalogWithPartialSeriesRecovery(
      api: api, accessToken: "token", libraries: libraries,
      remoteCatalogWriter: writer, onProgress: { m, f in reports.update { $0.append((m, f)) } })
    #expect(calls.value == ["2", "1"])
    #expect(empty.fetch.libraries == libraries)
    #expect(empty.fetch.entries.isEmpty)
    #expect(empty.warning == nil)
    #expect(reports.value.map(\.0) == ["Loading Stump series...", "No Stump series to import."])
    #expect(reports.value.map(\.1) == [0.15, 0.85])
    #expect(writer.state.value.itemReads.isEmpty)
    let complete = try await fetchStumpCatalogWithPartialSeriesRecovery(
      api: PartialFetchApi(
        series: { _ in [stumpSeries("s")] },
        detail: { _ in StumpSeriesDetailResult(entries: [stumpEntry("i", "s", reset: true)]) }),
      accessToken: "token", libraries: [stumpLibrary("1")], remoteCatalogWriter: writer,
      onProgress: { _, _ in })
    #expect(complete.fetch.entries == [stumpEntry("i", "s", reset: true)])
    #expect(complete.warning == nil)
    #expect(writer.state.value.itemReads.isEmpty)
  }

  @Test("Stump recovery excludes fetched ids and unrelated cache rows and keeps stored order")
  func stumpPreservationAndWarnings() async throws {
    let existing = [
      stumpItem("z", "failed"), stumpItem("new", "partial"),
      stumpItem("nil", "failed").copy { $0.remoteFileType = nil },
      stumpItem("a", "partial"), stumpItem("other", "ok"),
    ]
    let writer = RecordingCatalogWriter(existingItems: existing)
    let result = try await fetchStumpCatalogWithPartialSeriesRecovery(
      api: PartialFetchApi(
        series: { _ in [stumpSeries("failed"), stumpSeries("partial")] },
        detail: { series in
          if series.id == "failed" { throw MessageLessError() }
          return StumpSeriesDetailResult(
            entries: [stumpEntry("new", "partial", reset: true), stumpEntry("new2", "partial")],
            isIncomplete: true)
        }), accessToken: "token", libraries: [stumpLibrary("1")], remoteCatalogWriter: writer,
      onProgress: { _, _ in })
    #expect(
      result.fetch.entries.map { $0.item.id } == [
        "stump:item:new", "stump:item:new2", "stump:item:z", "stump:item:a",
      ])
    #expect(
      result.warning
        == StumpPartialCatalogWarning(
          failedSeriesCount: 1, incompleteSeriesCount: 1, preservedItemCount: 2))
    #expect(result.fetch.entries.allSatisfy { !$0.isExplicitUnreadReset })
    #expect(writer.state.value.itemReads == [.STUMP])
  }

  @Test("Stump series-list and cache-read failures abort without recovery")
  func stumpOuterErrors() async throws {
    for failingList in [true, false] {
      let api = PartialFetchApi(
        series: { _ in
          if failingList { throw TestError("list") }
          return [stumpSeries("failed")]
        }, detail: { _ in throw TestError("detail") })
      await #expect(throws: TestError(failingList ? "list" : "cache")) {
        try await fetchStumpCatalogWithPartialSeriesRecovery(
          api: api, accessToken: "token", libraries: [stumpLibrary("1")],
          remoteCatalogWriter: RecordingCatalogWriter(error: TestError("cache")),
          onProgress: { _, _ in })
      }
    }
  }
}

private struct MessageLessError: Error {}
private struct DefaultWriter: RemoteCatalogWriter {
  let calls = Recorder(0)
  func getItemsForSourceType(sourceType: SourceType) async throws -> [ReadableItem] { [] }
  func replaceSourceCatalog(
    sourceType: SourceType, libraries: [LibraryEntity], items: [ReadableItemEntity],
    syncGroups: [RemoteCatalogSyncGroupEntity]
  ) async throws {
    #expect(syncGroups.isEmpty)
    calls.update { $0 += 1 }
  }
  func applySourceCatalogDelta(delta: RemoteCatalogDelta) async throws {
    Issue.record("Unexpected delta")
  }
}
private struct GroupWriter: RemoteCatalogWriter {
  func getItemsForSourceType(sourceType: SourceType) async throws -> [ReadableItem] { [] }
  func getCatalogSyncGroups(sourceType: SourceType) async throws -> [RemoteCatalogSyncGroup] {
    [RemoteCatalogSyncGroup(groupId: "group", libraryId: nil, fingerprint: "fp")]
  }
  func replaceSourceCatalog(
    sourceType: SourceType, libraries: [LibraryEntity], items: [ReadableItemEntity],
    syncGroups: [RemoteCatalogSyncGroupEntity]
  ) async throws {}
  func applySourceCatalogDelta(delta: RemoteCatalogDelta) async throws {}
}
