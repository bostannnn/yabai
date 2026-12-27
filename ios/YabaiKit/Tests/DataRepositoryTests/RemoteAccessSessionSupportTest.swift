import CoreModel
import DataRepository
import Foundation
import Testing

struct RemoteAccessSessionSupportTest {
  @Test("runner retries with refreshed session and persists it")
  func runnerRetriesWithRefreshedSessionAndPersistsIt() async throws {
    let initial = AccessSession()
    let store = AccessStore(initial)
    let refreshCalls = Recorder<[String]>([])
    let attempts = Recorder<[String]>([])
    let runner = AccessTokenSessionRequestRunner<AccessSession, Void>(credentialStore: store,
      isUnauthorized: { $0 is Unauthorized }, refreshSession: { _, session in
        refreshCalls.update { $0.append(session.accessToken) }
        return session.copy { $0.accessToken = "fresh-access-token"; $0.refreshToken = "fresh-refresh-token" }
      })
    let result = try await runner.run(api: (), session: initial) { session in
      attempts.update { $0.append(session.accessToken) }
      if session.accessToken == "stale-access-token" { throw Unauthorized() }
      return session.accessToken
    }
    #expect(result == "fresh-access-token")
    #expect(refreshCalls.value == ["stale-access-token"])
    #expect(attempts.value == ["stale-access-token", "fresh-access-token"])
    #expect(store.sessionFlow.value?.accessToken == "fresh-access-token")
    #expect(store.sessionFlow.value?.refreshToken == "fresh-refresh-token")
  }
  @Test("runner refreshes only once for concurrent unauthorized requests")
  func runnerRefreshesOnlyOnceForConcurrentUnauthorizedRequests() async throws {
    let initial = AccessSession()
    let store = AccessStore(initial)
    let calls = Recorder(0)
    let staleCount = Recorder(0)
    let staleReached = AccessGate(), refreshStarted = AccessGate(), release = AccessGate()
    let runner = AccessTokenSessionRequestRunner<AccessSession, Void>(credentialStore: store,
      isUnauthorized: { $0 is Unauthorized }, refreshSession: { _, session in
        calls.update { $0 += 1 }
        await refreshStarted.open()
        await release.wait()
        return session.copy { $0.accessToken = "fresh-access-token"; $0.refreshToken = "fresh-refresh-token" }
      })
    let request: @Sendable () async throws -> String = {
      try await runner.run(api: (), session: initial) { session in
        if session.accessToken == "stale-access-token" {
          if staleCount.update({ $0 += 1; return $0 }) == 2 { await staleReached.open() }
          await staleReached.wait()
          throw Unauthorized()
        }
        return session.accessToken
      }
    }
    async let one = request()
    async let two = request()
    await staleReached.wait()
    await refreshStarted.wait()
    await release.open()
    #expect(try await one == "fresh-access-token")
    #expect(try await two == "fresh-access-token")
    #expect(calls.value == 1)
    #expect(store.sessionFlow.value?.accessToken == "fresh-access-token")
  }
  @Test func nonUnauthorizedAndCancellationNeverRefresh() async {
    let calls = Recorder(0)
    let runner = AccessTokenSessionRequestRunner<AccessSession, Void>(credentialStore: AccessStore(),
      isUnauthorized: { $0 is CancellationError || $0 is Unauthorized }, refreshSession: { _, session in
        calls.update { $0 += 1 }; return session
      })
    await #expect(throws: TestError("other")) {
      try await runner.run(api: (), session: AccessSession()) { _ -> String in throw TestError("other") }
    }
    await #expect(throws: CancellationError.self) {
      try await runner.run(api: (), session: AccessSession()) { _ -> String in throw CancellationError() }
    }
    #expect(calls.value == 0)
  }
  @Test func retryHappensOnlyOnceAndRefreshAndSaveFailuresPropagate() async {
    let store = AccessStore()
    let calls = Recorder(0)
    let runner = AccessTokenSessionRequestRunner<AccessSession, Void>(credentialStore: store,
      isUnauthorized: { $0 is Unauthorized }, refreshSession: { _, session in
        calls.update { $0 += 1 }; return session
      })
    let attempts = Recorder(0)
    await #expect(throws: Unauthorized.self) {
      try await runner.run(api: (), session: AccessSession()) { _ -> String in
        attempts.update { $0 += 1 }; throw Unauthorized()
      }
    }
    #expect(attempts.value == 2 && calls.value == 1)
    store.error.update { $0 = TestError("save") }
    await #expect(throws: TestError("save")) {
      try await runner.run(api: (), session: AccessSession()) { _ -> String in throw Unauthorized() }
    }
    let failing = AccessTokenSessionRequestRunner<AccessSession, Void>(credentialStore: store,
      isUnauthorized: { $0 is Unauthorized }, refreshSession: { _, _ in throw TestError("refresh") })
    await #expect(throws: TestError("refresh")) {
      try await failing.run(api: (), session: AccessSession()) { _ -> String in throw Unauthorized() }
    }
  }
  @Test func earlyRenewalUsesCurrentSessionAndOneHourBackoff() async throws {
    let initial = AccessSession()
    let store = AccessStore(initial)
    let clock = Recorder<Int64>(10)
    let calls = Recorder(0)
    let runner = AccessTokenSessionRequestRunner<AccessSession, Void>(credentialStore: store,
      isUnauthorized: { $0 is Unauthorized }, refreshSession: { _, session in
        calls.update { $0 += 1 }
        return session.copy { $0.accessToken = "fresh" }
      }, wantsEarlyRenewal: { _ in true }, nowEpochMillis: { clock.value })
    #expect(try await runner.run(api: (), session: initial) { $0.accessToken } == "fresh")
    #expect(store.sessionFlow.value?.accessToken == "fresh")
    clock.update { $0 += 3_599_999 }
    // Kotlin's cooldown returns the passed session, even when the store is newer.
    #expect(try await runner.run(api: (), session: initial) { $0.accessToken } == initial.accessToken)
    #expect(calls.value == 1)
    clock.update { $0 += 1 }
    #expect(try await runner.run(api: (), session: initial) { $0.accessToken } == "fresh")
    #expect(calls.value == 1) // current token differs, so it wins under the mutex
    let current = try #require(store.sessionFlow.value)
    _ = try await runner.run(api: (), session: current) { $0.accessToken }
    #expect(calls.value == 2)
  }
  @Test func failedEarlyRenewalKeepsSessionAndWaitsAnHour() async throws {
    let initial = AccessSession()
    let store = AccessStore(initial)
    let clock = Recorder<Int64>(100)
    let calls = Recorder(0)
    let runner = AccessTokenSessionRequestRunner<AccessSession, Void>(credentialStore: store,
      isUnauthorized: { $0 is Unauthorized }, refreshSession: { _, _ in
        calls.update { $0 += 1 }; throw TestError("temporary")
      }, wantsEarlyRenewal: { _ in true }, nowEpochMillis: { clock.value })
    for elapsed in [Int64(0), 3_599_999, 3_600_000] {
      clock.update { $0 = 100 + elapsed }
      #expect(try await runner.run(api: (), session: initial) { $0 } == initial)
      #expect(calls.value == (elapsed < 3_600_000 ? 1 : 2))
      #expect(store.sessionFlow.value == initial)
    }
  }
  @Test func earlySaveFailureKeepsSessionAndEarlyCancellationPropagates() async throws {
    let store = AccessStore()
    store.error.update { $0 = TestError("save") }
    let runner = AccessTokenSessionRequestRunner<AccessSession, Void>(credentialStore: store,
      isUnauthorized: { _ in false }, refreshSession: { _, session in session.copy { $0.accessToken = "new" } },
      wantsEarlyRenewal: { _ in true })
    #expect(try await runner.run(api: (), session: AccessSession()) { $0 } == AccessSession())
    #expect(store.sessionFlow.value == AccessSession())
    let cancelling = AccessTokenSessionRequestRunner<AccessSession, Void>(credentialStore: store,
      isUnauthorized: { _ in true }, refreshSession: { _, _ in throw CancellationError() },
      wantsEarlyRenewal: { _ in true })
    await #expect(throws: CancellationError.self) {
      try await cancelling.run(api: (), session: AccessSession()) { $0 }
    }
  }
  @Test func fixRound1CancelledEarlyRenewalSkipsRequestBlock() async {
    let initial = AccessSession()
    let store = AccessStore(initial)
    let runner = AccessTokenSessionRequestRunner<AccessSession, Void>(
      credentialStore: store, isUnauthorized: { _ in false },
      refreshSession: { _, _ in throw URLError(.cancelled) }, wantsEarlyRenewal: { _ in true })
    await #expect(throws: CancellationError.self) {
      try await runner.run(api: (), session: initial) { _ in
        Issue.record("Request ran after cancelled renewal")
      }
    }
    #expect(!Task.isCancelled)
    #expect(store.sessionFlow.value == initial)
  }

  @Test func fixRound1CancelledRequestSkipsUnauthorizedRecovery() async {
    let runner = AccessTokenSessionRequestRunner<AccessSession, Void>(
      credentialStore: AccessStore(), isUnauthorized: { _ in true },
      refreshSession: { _, session in
        Issue.record("Attempted to refresh after request cancellation")
        return session
      })
    await #expect(throws: CancellationError.self) {
      try await runner.run(api: (), session: AccessSession()) { _ -> String in
        throw URLError(.cancelled)
      }
    }
    #expect(!Task.isCancelled)
  }

  @Test func missingStoreSessionFallsBackToPassedSession() async throws {
    let store = AccessStore(nil)
    let runner = AccessTokenSessionRequestRunner<AccessSession, Void>(credentialStore: store,
      isUnauthorized: { $0 is Unauthorized }, refreshSession: { _, session in session.copy { $0.accessToken = "new" } })
    #expect(try await runner.run(api: (), session: AccessSession()) {
      if $0.accessToken != "new" { throw Unauthorized() }; return $0.accessToken
    } == "new")
  }
}

extension RemoteAccessSessionSupportTest {
  @Test func oldRequestCannotRetryWithReplacementCredentials() async throws {
    let old = AccessSession()
    let replacement = old.copy { $0.username = "other"; $0.accessToken = "replacement" }
    let store = AccessStore(old)
    let runner = AccessTokenSessionRequestRunner<AccessSession, Void>(
      credentialStore: store, isUnauthorized: { $0 is Unauthorized }, refreshSession: { _, s in s })
    await #expect(throws: Unauthorized.self) {
      try await runner.run(api: (), session: old) { session in
        if session == old { try await store.save(session: replacement); throw Unauthorized() }
        Issue.record("Retried the old request with another account")
      }
    }
    #expect(store.sessionFlow.value == replacement)
  }

  @Test func concurrentRenewalAndFailoverKeepBothChanges() async throws {
    let old = AccessSession(backupBaseUrl: "https://backup.example")
    let store = AccessStore(old)
    let started = AccessGate(), release = AccessGate()
    let runner = AccessTokenSessionRequestRunner<AccessSession, Void>(
      credentialStore: store, isUnauthorized: { $0 is Unauthorized }, refreshSession: { _, session in
        await started.open()
        await release.wait()
        return session.copy { $0.accessToken = "fresh"; $0.refreshToken = "rotated" }
      })
    let request = Task {
      try await runner.run(api: (), session: old) { session in
        if session.accessToken == old.accessToken { throw Unauthorized() }
      }
    }
    await started.wait()
    let address = Task {
      try await runWithStoredSessionAddressFailover(sessionStore: store, session: old, createApi: { $0 }) { url, _ in
        if url == old.baseUrl { throw URLError(.cannotConnectToHost) }
      }
    }
    for _ in 0..<100 where store.sessionFlow.value?.activeBaseUrl == nil { await Task.yield() }
    await release.open()
    try await request.value
    try await address.value
    #expect(store.sessionFlow.value == old.copy {
      $0.accessToken = "fresh"; $0.refreshToken = "rotated"; $0.activeBaseUrl = old.backupBaseUrl
    })
  }
}

extension RemoteAccessSessionSupportTest {
  @Test func renewalCannotReplaceSameAccountSignIn() async throws {
    let old = AccessSession()
    let replacement = old.copy { $0.accessToken = "login"; $0.refreshToken = "login-refresh" }
    let store = credentialStore(MemorySecureStorage())
    try await store.save(session: old)
    let runner = AccessTokenSessionRequestRunner<AccessSession, Void>(
      credentialStore: store, isUnauthorized: { $0 is Unauthorized }, refreshSession: { _, session in
        try await store.clear()
        try await store.save(session: replacement)
        return session.copy { $0.accessToken = "late"; $0.refreshToken = "late-refresh" }
      })
    await #expect(throws: Unauthorized.self) {
      try await runner.run(api: (), session: old) { if $0 == old { throw Unauthorized() } }
    }
    #expect(store.sessionFlow.value == replacement)
  }

  @Test func unchangedAddressFinishesDuringRenewal() async throws {
    let old = AccessSession(activeBaseUrl: "https://example.com")
    let store = AccessStore(old)
    let started = AccessGate(), release = AccessGate()
    let runner = AccessTokenSessionRequestRunner<AccessSession, Void>(
      credentialStore: store, isUnauthorized: { _ in true }, refreshSession: { _, session in
        await started.open()
        await release.wait()
        return session.copy { $0.accessToken = "fresh" }
      })
    let renewal = Task {
      try await runner.run(api: (), session: old) { if $0 == old { throw Unauthorized() } }
    }
    await started.wait()
    // Break the deadlock on regression. The assertion checks ordering, not elapsed time.
    let watchdog = Task {
      try await Task.sleep(for: .seconds(3))
      Issue.record("Unchanged address waited for renewal")
      await release.open()
    }
    try await runWithStoredSessionAddressFailover(sessionStore: store, session: old, createApi: { $0 }) { _, _ in }
    #expect(store.saves.value.isEmpty)
    watchdog.cancel()
    await release.open()
    try await renewal.value
  }

  @Test func cancelledAtRotationStillCommitsPair() async throws {
    let storage = MemorySecureStorage()
    let store = credentialStore(storage)
    let old = AccessSession(), fresh = AccessSession(accessToken: "fresh", refreshToken: "rotated")
    try await store.save(session: old)
    let runner = AccessTokenSessionRequestRunner<AccessSession, Void>(
      credentialStore: store, isUnauthorized: { _ in true }, refreshSession: { _, _ in
        withUnsafeCurrentTask { $0?.cancel() }
        return fresh
      })
    let task = Task {
      try await runner.run(api: (), session: old) { if $0 == old { throw Unauthorized() } }
    }
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(store.sessionFlow.value == fresh)
    #expect(credentialStore(storage).sessionFlow.value == fresh)
  }
}
