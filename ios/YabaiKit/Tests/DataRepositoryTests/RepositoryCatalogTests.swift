import CoreDatabase
import CoreModel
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
    #expect(Set([delta, delta]).count == 1)
    #expect(
      Set([
        StoredRemoteCatalog(libraries: [], items: []),
        StoredRemoteCatalog(libraries: [], items: []),
      ]).count == 1)
    #expect(
      RemoteSyncCapability(sourceType: .GRIMMORY, supportedArtifacts: [.PROGRESS]).supports(
        artifact: .PROGRESS))
    #expect(
      !RemoteSyncCapability(sourceType: .GRIMMORY, supportedArtifacts: []).supports(
        artifact: .PROGRESS))
    #expect(
      RemoteArtifactFlushRequest(items: []).artifacts
        == ModelOrderedSet(RemoteSyncArtifact.allCases))
    let failure = SourceProgressSyncFailure(sourceType: .GRIMMORY, throwable: TestError("error"))
    #expect(failure == failure.copy { _ in })
    #expect(Set([failure, failure]).count == 1)
    let classError = NSError(domain: "test", code: 1)
    #expect(
      SourceProgressSyncFailure(sourceType: .GRIMMORY, throwable: classError)
        == SourceProgressSyncFailure(sourceType: .GRIMMORY, throwable: classError))
    let fetch = RemoteCatalogFetch(libraries: [refreshLibrary()], entries: [book("1")])
    #expect(Set([fetch, fetch]).count == 1)
    let push = RemoteCatalogProgressPushResult(session: "session", failures: [TestError("error")])
    #expect(Set([push, push]).count == 1)
    let outcome = RemoteCatalogSyncOutcome(
      libraryCount: 0, itemCount: 0, supportedFormatCounts: [:],
      session: "session", progressPushFailures: [TestError("error")])
    #expect(outcome.hasCatalogChanges)
    #expect(Set([outcome, outcome]).count == 1)
  }

  @Test(
    "finalize forwards sync groups and format order and clears stale duplicates after replacement")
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
        #expect(store.state.value.clears == (message == "saving" ? [] : [book("z").id, book("a").id]))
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
    #expect(try await writer.getStoredSourceCatalog(sourceType: .GRIMMORY) == nil)
    #expect(try await writer.getCatalogSyncGroups(sourceType: .GRIMMORY) == [])
    try await writer.replaceSourceCatalog(sourceType: .GRIMMORY, libraries: [], items: [])
    #expect(concrete.calls.value == 1)
    let override: any RemoteCatalogWriter = GroupWriter()
    #expect(
      try await override.getCatalogSyncGroups(sourceType: .GRIMMORY) == [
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

}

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
