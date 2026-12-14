import CoreModel
import CryptoKit
import DataRepository
import Foundation
import Testing

private final class PendingRenewalURLProtocol: URLProtocol, @unchecked Sendable {
  static let started = AccessGate()
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func startLoading() { Task { await Self.started.open() } }
  override func stopLoading() {}
}

private final class FailingSuspendedStorage: SessionSecureStorage {
  let memory: MemorySecureStorage
  let started = AsyncStream<Void>.makeStream()
  let release = DispatchSemaphore(value: 0)
  init(_ memory: MemorySecureStorage) { self.memory = memory }
  func read(account: String) throws -> Data? { try memory.read(account: account) }
  func write(account: String, data: Data) throws { try failAfterRelease() }
  func delete(account: String) throws { try failAfterRelease() }
  private func failAfterRelease() throws {
    started.continuation.yield(())
    release.wait()
    throw TestError("storage failure during cancellation")
  }
}

struct AccessFixRoundOneTests {
  @Test func cancelledURLSessionEarlyRenewalMustEscape() async throws {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [PendingRenewalURLProtocol.self]
    let transport = URLSession(configuration: configuration)
    defer { transport.invalidateAndCancel() }
    let url = try #require(URL(string: "https://renewal.invalid/token"))
    let blocks = Recorder(0), transportCode = Recorder<Int?>(nil)
    let initial = AccessSession(), store = AccessStore()
    let runner = AccessTokenSessionRequestRunner<AccessSession, Void>(credentialStore: store,
      isUnauthorized: { _ in false }, refreshSession: { _, session in
        do { _ = try await transport.data(from: url); return session }
        catch { transportCode.update { $0 = (error as NSError).code }; throw error }
      }, wantsEarlyRenewal: { _ in true })
    let task = Task {
      try await runner.run(api: (), session: initial) {
        blocks.update { $0 += 1 }; return $0.accessToken
      }
    }
    await PendingRenewalURLProtocol.started.wait()
    task.cancel()
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(transportCode.value == URLError.cancelled.rawValue)
    #expect(blocks.value == 0)
    #expect(store.saves.value.isEmpty && store.sessionFlow.value == initial)
  }

  @Test(arguments: [false, true])
  func cancelledEarlyRefreshOrSaveFailureMustEscape(failSave: Bool) async {
    let started = AccessGate(), release = AccessGate(), blocks = Recorder(0)
    let store = AccessStore()
    store.error.update { $0 = TestError("save") }
    let runner = AccessTokenSessionRequestRunner<AccessSession, Void>(credentialStore: store,
      isUnauthorized: { _ in false }, refreshSession: { _, session in
        await started.open(); await release.wait()
        if !failSave { throw TestError("refresh") }
        return session
      }, wantsEarlyRenewal: { _ in true })
    let task = Task {
      try await runner.run(api: (), session: AccessSession()) { session in
        blocks.update { $0 += 1 }; return session
      }
    }
    await started.wait(); task.cancel(); await release.open()
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(blocks.value == 0 && store.saves.value.isEmpty)
  }

  @Test func cancelledRunnerRequestSkipsUnauthorizedRecovery() async {
    let started = AccessGate(), release = AccessGate(), predicates = Recorder(0)
    let runner = AccessTokenSessionRequestRunner<AccessSession, Void>(credentialStore: AccessStore(),
      isUnauthorized: { _ in predicates.update { $0 += 1 }; return false },
      refreshSession: { _, session in session })
    let task = Task {
      try await runner.run(api: (), session: AccessSession()) { _ -> String in
        await started.open(); await release.wait(); throw URLError(.cancelled)
      }
    }
    await started.wait(); task.cancel(); await release.open()
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(predicates.value == 0)
  }

  @Test func cancelledTokenRequestMustNotRenewOrRetry() async {
    let started = AccessGate(), release = AccessGate(), renewals = Recorder(0), attempts = Recorder(0)
    let renewal = TokenRenewal<AccessSession>(isUnauthorized: { $0 is Unauthorized }, refreshSession: { _ in
      renewals.update { $0 += 1 }; return AccessSession(accessToken: "new")
    }, tokensOf: { ($0.accessToken, $0.refreshToken) })
    let tokens = RefreshingTokens(accessToken: "old", refreshToken: "refresh", renewal: renewal)
    let task = Task {
      try await tokens.run { token in
        attempts.update { $0 += 1 }
        if token == "old" { await started.open(); await release.wait(); throw Unauthorized() }
        return token
      }
    }
    await started.wait(); task.cancel(); await release.open()
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(renewals.value == 0 && attempts.value == 1)
    #expect(tokens.result(value: ()).accessToken == "old")
    #expect(tokens.result(value: ()).refreshedSession == nil)
  }

  @Test(arguments: [URLError.cancelled, .timedOut])
  func cancelledFailoverDoesNotRetryPersistOrRecordFailure(code: URLError.Code) async {
    let started = AccessGate(), release = AccessGate(), attempts = Recorder(0)
    let initial = AccessSession(backupBaseUrl: "https://backup.example.com"), policy = RemoteSourceConnectivityPolicy()
    let store = AccessStore(initial)
    let task = Task {
      do {
        return try await runWithStoredSessionAddressFailover(sessionStore: store, session: initial, createApi: { $0 }) { address, _ in
          attempts.update { $0 += 1 }
          if address == initial.baseUrl { await started.open(); await release.wait(); throw URLError(code) }
          return address
        }
      } catch is CancellationError { throw CancellationError() }
      catch { policy.recordReaderContentFailure(.GRIMMORY, throwable: error); throw error }
    }
    await started.wait(); task.cancel(); await release.open()
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(attempts.value == 1 && store.saves.value.isEmpty)
    #expect(store.sessionFlow.value == initial)
    #expect(policy.reachabilityFor(.GRIMMORY) == .Unknown)
  }

  @Test func cancelledPushLoopRethrowsBeforeRecordingFailure() async {
    let policy = RemoteSourceConnectivityPolicy()
    let task = Task {
      withUnsafeCurrentTask { $0?.cancel() }
      let failure = URLError(.cancelled)
      try rethrowIfServerAddressUnreachable(failure)
      policy.recordProgressSyncFailure(.GRIMMORY, throwable: failure)
    }
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(policy.reachabilityFor(.GRIMMORY) == .Unknown)
  }

  @Test(arguments: [false, true])
  func cancelledStorageFailureMustNotBecomePersistenceError(clear: Bool) async throws {
    let memory = MemorySecureStorage(), initial = AccessSession()
    try await credentialStore(memory).save(session: initial)
    let saved = memory.state.value.values
    let storage = FailingSuspendedStorage(memory), store = credentialStore(storage)
    let task = Task {
      if clear { try await store.clear() }
      else { try await store.save(session: AccessSession(accessToken: "new")) }
    }
    var started = storage.started.stream.makeAsyncIterator()
    _ = await started.next()
    task.cancel(); storage.release.signal()
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(store.sessionFlow.value == initial && memory.state.value.values == saved)
  }

  @Test func uriParseFailureMustPreserveOriginal() {
    let url = "https://primary.example.com/covers/Book[Digital].jpg?apiKey=secret"
    let session = AccessSession(baseUrl: "https://primary.example.com", activeBaseUrl: "https://backup.example.com")
    #expect(rewriteRemoteAssetUrlForActiveServer(url: url, session: session) == url)
    #expect(artifactItem().coverIdentityFileSegment(coverUrl: url) == "cover-10e25b57c4d2181b")
    #expect(normalizeServerBaseUrl(baseUrl: "https://example.com/library[1]") == nil)
    #expect(validateServerBaseUrl(baseUrl: "https://example.com/library[1]") == .invalid(message: SERVER_URL_SCHEME_MESSAGE))
  }

  @Test(arguments: ["[", "]", "{", "}", "|", "\\", "^", "`", "\"", "<", ">", " ", "%", "%2", "%xz"])
  func illegalRawPathCharactersUseFallbackButEncodedFormsWork(raw: String) {
    let session = AccessSession(baseUrl: "https://primary.example.com", activeBaseUrl: "https://backup.example.com")
    let path = "/covers/Book" + raw + "-Digital.jpg"
    let original = session.baseUrl + path + "?apiKey=secret"
    let hash = SHA256.hash(data: Data(original.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
    #expect(rewriteRemoteAssetUrlForActiveServer(url: original, session: session) == original)
    #expect(artifactItem().coverIdentityFileSegment(coverUrl: original) == "cover-" + hash)
    #expect(normalizeServerBaseUrl(baseUrl: original) == nil)
    #expect(validateServerBaseUrl(baseUrl: original) == .invalid(message: SERVER_URL_SCHEME_MESSAGE))
    let encoded = raw.utf8.map { String(format: "%%%02X", $0) }.joined()
    let encodedPath = "/covers/Book" + encoded + "-Digital.jpg"
    let valid = session.baseUrl + encodedPath + "?apiKey=secret"
    // Letters/digits in malformed escape examples become unescaped on reconstruction.
    let rendered = raw.replacingOccurrences(of: "%", with: "%25")
    let renderedPath = "/covers/Book" + (raw.hasPrefix("%") ? rendered : encoded) + "-Digital.jpg"
    #expect(normalizeServerBaseUrl(baseUrl: valid) == valid)
    #expect(rewriteRemoteAssetUrlForActiveServer(url: valid, session: session) == "https://backup.example.com" + renderedPath + "?apiKey=secret")
    #expect(artifactItem().coverIdentityFileSegment(coverUrl: valid) == "cover-" + (session.baseUrl + renderedPath).toStableCacheHashSegment())
  }

  @Test func serverAuthorityRejectsInvalidIPv4AndNumericLastDNSLabel() {
    for url in ["http://192.168.1.256:8080", "http://1.2.3", "http://example.123"] {
      #expect(normalizeServerBaseUrl(baseUrl: url) == nil)
      #expect(validateServerBaseUrl(baseUrl: url) == .invalid(message: SERVER_URL_SCHEME_MESSAGE))
    }
    for url in ["http://192.168.1.255:8080", "http://nas.local:5000", "https://my-server.example.com", "http://[::1]:8080"] {
      #expect(normalizeServerBaseUrl(baseUrl: url) == url)
      #expect(validateServerBaseUrl(baseUrl: url) == .valid(normalizedBaseUrl: url,
        cleartextWarningMessage: url.hasPrefix("http:") ? HTTP_WARNING_MESSAGE : nil))
    }
  }
}
