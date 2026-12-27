import AppCore
import CoreModel
import DataKavita
import DataRepository
import FeatureSettings
import Foundation
import Synchronization
import Testing

@testable import AppKavita

struct KavitaAdditionsTest {
  private let initial = storedSession(accessToken: "old")
  private let fresh = KavitaSession(
    accessToken: "new", refreshToken: "new-refresh", apiKey: "new-key")

  private func ready(password: String? = nil) -> KavitaSyncReady {
    KavitaSyncReady(
      request: KavitaCatalogSyncRequest(
        displayName: "Renamed", baseUrl: "https://new.example", backupBaseUrl: initial.baseUrl,
        activeBaseUrl: initial.baseUrl, username: initial.username, password: password),
      activeConnection: RemoteSourceConnectionUiState(source: .KAVITA),
      fallbackSession: initial, successConnectionMessage: "", failurePrefix: "")
  }

  @Test func addedToStoredSessionMapsEveryFieldAndPreservesLiteralStrings() {
    let saved = fresh.toStoredSession(
      displayName: "Café", baseUrl: "primary", backupBaseUrl: "backup", activeBaseUrl: "active",
      username: "user")
    #expect(saved.sourceType == .KAVITA)
    #expect(
      saved
        == KavitaStoredSession(
          displayName: "Café", baseUrl: "primary", backupBaseUrl: "backup", activeBaseUrl: "active",
          username: "user", accessToken: "new", refreshToken: "new-refresh", apiKey: "new-key"))
    #expect(saved.toKavitaSession() == fresh)
    let decomposed = saved.copy { $0.displayName = "Cafe\u{301}" }
    #expect(Set([saved, decomposed]).count == 2)
    #expect(saved.withActiveBaseUrl("other").activeBaseUrl == "other")
    #expect(saved.activeBaseUrl == "active")
  }

  @Test func addedWithTokensRetainsMissingRefreshTokenAndApiKey() {
    let updated = initial.withTokens(
      KavitaSession(accessToken: "new", refreshToken: nil, apiKey: nil))
    #expect(updated == storedSession(accessToken: "new"))
  }

  @Test func addedSaveRenewedTokensSkipsAnotherAccountAndSignedOutStore() async throws {
    let other = initial.copy { $0.username = "other" }
    let store = FakeStore(other)
    try await store.saveRenewedTokens(renewed: fresh, runSession: initial)
    #expect(store.sessionFlow.value == other)
    try await store.clear()
    try await store.saveRenewedTokens(renewed: fresh, runSession: initial)
    #expect(store.sessionFlow.value == nil)
    #expect(store.saveCount == 0)
  }

  @Test func addedSaveAfterRunPersistsPasswordSignInOnlyAtCompletion() async throws {
    let store = FakeStore(initial)
    let preparation = ready(password: "password")
    try await store.renewedTokensSaver(preparation: preparation)(fresh)
    #expect(store.saveCount == 0)
    try await store.saveAfterRun(preparation: preparation, session: fresh, activeBaseUrl: nil)
    #expect(
      store.sessionFlow.value
        == KavitaStoredSession(
          displayName: "Renamed", baseUrl: "https://new.example", backupBaseUrl: initial.baseUrl,
          activeBaseUrl: initial.baseUrl, username: "reader", accessToken: "new",
          refreshToken: "new-refresh", apiKey: "new-key"))
  }

  @Test func addedSaveAfterRunUpdatesNameAndAddressesWithoutRevertingStoredTokens() async throws {
    let store = FakeStore(initial)
    let preparation = ready()
    try await store.renewedTokensSaver(preparation: preparation)(fresh)
    #expect(store.sessionFlow.value == initial.withTokens(fresh))
    let newest = KavitaSession(
      accessToken: "reader", refreshToken: "reader-refresh", apiKey: "reader-key")
    try await store.saveRenewedTokens(renewed: newest, runSession: initial.withTokens(fresh))
    try await store.saveAfterRun(
      preparation: preparation, session: fresh, activeBaseUrl: "https://new.example")
    #expect(
      store.sessionFlow.value
        == KavitaStoredSession(
          displayName: "Renamed", baseUrl: "https://new.example", backupBaseUrl: initial.baseUrl,
          activeBaseUrl: "https://new.example", username: "reader", accessToken: "reader",
          refreshToken: "reader-refresh", apiKey: "reader-key"))
  }

  @Test func addedSessionToSaveForLoginRenewalAndUnchangedRun() async throws {
    let api = FakeApi(refreshedSession: fresh)
    let pair = initial.toKavitaSession()
    let login = KavitaRunTokens(api: api, initial: pair, isNewSignIn: true)
    #expect(login.sessionToSave == pair)
    let saved = KavitaRunTokens(api: api, initial: pair)
    #expect(saved.sessionToSave == nil)
    for tokens in [saved, login] {
      try await tokens.run { token, _ in
        if token == "old" { throw KavitaUnauthorizedException() }
      }
      #expect(tokens.sessionToSave == fresh)
    }
  }

  @Test func addedTwoConcurrentRejectedRequestsRenewOnce() async throws {
    let api = FakeApi(refreshedSession: fresh)
    let saved = Mutex<[KavitaSession]>([])
    let tokens = KavitaRunTokens(api: api, initial: initial.toKavitaSession()) { pair in
      saved.withLock { $0.append(pair) }
    }
    // Both calls must have read the original pair before either one can try to renew.
    let rejected = CurrentValueFlow(0)
    let request: @Sendable () async throws -> [String?] = {
      try await tokens.run { token, key in
        if token == "old" {
          rejected.update { $0 += 1 }
          for try await count in rejected where count == 2 { break }
          throw KavitaUnauthorizedException()
        }
        return [token, key]
      }
    }
    async let a = request()
    async let b = request()
    let pairs = try await [a, b]
    #expect(pairs == [["new", "new-key"], ["new", "new-key"]])
    #expect(api.refreshCount == 1)
    #expect(saved.withLock { $0 } == [fresh])
  }

  @Test func addedBoundedRequestsPreserveInputOrderAcrossOutOfOrderCompletions() async throws {
    let state = Mutex((active: 0, peak: 0, completed: [Int]()))
    let secondDone = CurrentValueFlow(false)
    let inputs = Array(0..<15)
    let results = try await fetchKavitaInOrder(inputs, concurrency: 2) { index in
      state.withLock {
        $0.active += 1
        $0.peak = max($0.peak, $0.active)
      }
      if index == 0 {
        for try await done in secondDone where done { break }
      }
      state.withLock {
        $0.completed.append(index)
        $0.active -= 1
      }
      if index == 1 { secondDone.set(true) }
      return index * 2
    }
    let recorded = state.withLock { $0 }
    #expect(recorded.completed.first == 1)
    #expect(recorded.peak <= 2)
    #expect(results == inputs.map { $0 * 2 })
  }

  @Test func addedBoundedRequestsCancelAndJoinSiblingsOnFailure() async throws {
    let waiting = CurrentValueFlow(false)
    let cancelled = Mutex(false)
    do {
      _ = try await fetchKavitaInOrder([0, 1, 2], concurrency: 2) { index -> Int in
        if index == 0 {
          for try await ready in waiting where ready { break }
          throw KavitaError("first failure")
        }
        #expect(index == 1)
        waiting.set(true)
        defer { cancelled.withLock { $0 = Task.isCancelled } }
        try await Task.sleep(for: .seconds(5))
        return index
      }
      Issue.record("Expected failure")
    } catch let error as KavitaError {
      #expect(error.message == "first failure")
    }
    #expect(cancelled.withLock { $0 })
  }

  @Test func addedV4FingerprintPreservesSeparatorsOrderAndLiteralMarkerIdentity() throws {
    let entry = KavitaSeriesEntry(
      id: "12", libraryId: "5", title: "Series", format: .CBZ, pages: 24,
      addedAtEpochMillis: 100, lastChapterAddedAtEpochMillis: 200,
      coverUrl: "cover?seriesId=12&apiKey=secret&extra=1",
      writers: [" z ", "A", "a", " \t", "A"], pencillers: ["P"], publishers: ["Pub"],
      genres: ["genre"], tags: ["tag"], languages: ["en"], pagesRead: 2, latestReadDate: "date")
    func marker(_ chapter: String, library: String? = "5") -> KavitaSeriesUpdateEntry {
      KavitaSeriesUpdateEntry(
        seriesId: "12", libraryId: library, createdAtEpochMillis: 300,
        chapterId: chapter, volumeId: "7", count: 1)
    }
    let updates = [marker("é"), marker("e\u{301}"), marker("é"), marker("ignore", library: nil)]
    let group = try single(
      buildKavitaSeriesSyncGroups(
        series: [entry], recentlyUpdatedSeries: updates, nowEpochMillis: 999))
    let expected =
      "v4\u{1f}12\u{1f}5\u{1f}Series\u{1f}CBZ\u{1f}24\u{1f}100\u{1f}200\u{1f}cover?seriesId=12"
      + "\u{1f}A\u{1e}a\u{1e}A\u{1e}z\u{1f}P\u{1f}Pub\u{1f}genre\u{1f}tag\u{1f}en"
      + "\u{1f}read\u{1f}2\u{1f}date\u{1f}recent\u{1f}12\u{1f}5\u{1f}300\u{1f}e\u{301}\u{1f}7\u{1f}1"
      + "\u{1e}12\u{1f}5\u{1f}300\u{1f}é\u{1f}7\u{1f}1"
    #expect(group.groupId == "kavita:library:5::12")
    #expect(group.updatedAtEpochMillis == 999)
    #expect(Array(group.fingerprint.utf8) == Array(expected.utf8))
    let old = RemoteCatalogSyncGroup(
      groupId: group.groupId, libraryId: group.libraryId, fingerprint: expected)
    let rotated = entry.copy { $0.coverUrl = "cover?seriesId=12&apiKey=new" }
    #expect(
      selectChangedKavitaSeries(
        series: [rotated], existingSyncGroups: [old],
        recentlyUpdatedSeries: updates.reversed()
      ).isEmpty)
  }
}

extension KavitaAdditionsTest {
  @Test func completedSyncCannotRestoreOldAccount() async throws {
    let other = initial.copy { $0.username = "other" }
    let store = FakeStore(other)
    try await store.saveAfterRun(preparation: ready(), session: nil, activeBaseUrl: nil)
    #expect(store.sessionFlow.value == other)
  }
}

extension KavitaAdditionsTest {
  @Test func staleRunCannotChangeSameAccountSignIn() async throws {
    let replacement = initial.copy {
      $0.accessToken = "login"; $0.refreshToken = "login-refresh"
      $0.displayName = "New name"; $0.backupBaseUrl = "https://other.example"
    }
    let store = FakeStore(initial)
    let save = store.renewedTokensSaver(preparation: ready())
    try await store.clear()
    try await store.save(session: replacement)
    try await save(fresh)
    #expect(store.sessionFlow.value == replacement)
    try await store.saveAfterRun(preparation: ready(), session: fresh, activeBaseUrl: nil)
    #expect(store.sessionFlow.value == replacement)
  }
}
