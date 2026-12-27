import CoreModel
import DataRepository
import Foundation
import Testing

struct RemoteServerAddressFailoverTest {
  private let primary = "https://primary.example.com"
  private let backup = "https://backup.example.com"
  private let active = "https://tailscale.example.ts.net"
  private func session(_ source: SourceType = .KAVITA) -> AccessSession {
    AccessSession(sourceType: source, baseUrl: primary, backupBaseUrl: backup, activeBaseUrl: active)
  }
  @Test("run with server address failover retries backup after network failure")
  func runWithServerAddressFailoverRetriesBackupAfterNetworkFailure() async throws {
    var attempts: [String] = []
    let result = try await runWithServerAddressFailover(baseUrl: primary, backupBaseUrl: backup, activeBaseUrl: nil) {
      attempts.append($0)
      if $0 == primary { throw URLError(.cannotConnectToHost) }; return "ok"
    }
    #expect(attempts == [primary, backup])
    #expect(result.value == "ok" && result.activeBaseUrl == backup)
  }
  @Test("run with server address failover tries persisted active backup first")
  func runWithServerAddressFailoverTriesPersistedActiveBackupFirst() async throws {
    var attempts: [String] = []
    let result = try await runWithServerAddressFailover(baseUrl: primary, backupBaseUrl: backup, activeBaseUrl: backup) {
      attempts.append($0); return "ok"
    }
    #expect(attempts == [backup])
    #expect(result.value == "ok" && result.activeBaseUrl == backup)
  }
  @Test("run with stored session address failover persists the working address")
  func runWithStoredSessionAddressFailoverPersistsTheWorkingAddress() async throws {
    let initial = session().copy { $0.activeBaseUrl = nil }
    let store = AccessStore(initial)
    let result = try await runWithStoredSessionAddressFailover(sessionStore: store, session: initial, createApi: { $0 }) { api, _ in
      if api == primary { throw URLError(.cannotConnectToHost) }; return api
    }
    #expect(result == backup)
    #expect(store.sessionFlow.value?.activeBaseUrl == backup)
  }
  @Test("rewrite remote asset url uses active server for rotated host urls")
  func rewriteRemoteAssetUrlUsesActiveServerForRotatedHostUrls() {
    #expect(rewriteRemoteAssetUrlForActiveServer(
      url: "https://tailscale-old.example.ts.net/api/Image/chapter-cover?chapterId=21&apiKey=secret", session: session()) ==
      active + "/api/Image/chapter-cover?chapterId=21&apiKey=secret")
    #expect(rewriteRemoteAssetUrlForActiveServer(url: "file:///tmp/cover.jpg", session: session()) == "file:///tmp/cover.jpg")
    #expect(rewriteRemoteAssetUrlForActiveServer(url: nil, session: session()) == nil)
  }
  @Test("rewrite remote asset url preserves active server subpath")
  func rewriteRemoteAssetUrlPreservesActiveServerSubpath() {
    let s = session().copy { $0.baseUrl += "/kavita"; $0.backupBaseUrl = backup + "/kavita"; $0.activeBaseUrl = active + "/kavita" }
    #expect(rewriteRemoteAssetUrlForActiveServer(url: primary + "/kavita/api/Image/chapter-cover?chapterId=21&apiKey=secret", session: s) ==
            active + "/kavita/api/Image/chapter-cover?chapterId=21&apiKey=secret")
  }
  @Test("rewrite remote asset url swaps configured subpath when active server differs")
  func rewriteRemoteAssetUrlSwapsConfiguredSubpathWhenActiveServerDiffers() {
    let s = session(.GRIMMORY).copy { $0.baseUrl += "/kavita"; $0.backupBaseUrl = backup + "/reader"; $0.activeBaseUrl = active + "/reader" }
    #expect(rewriteRemoteAssetUrlForActiveServer(url: primary + "/kavita/api/v1/media/book/12/thumbnail", session: s) ==
            active + "/reader/api/v1/media/book/12/thumbnail")
  }
  @Test("rewrite remote asset url leaves external absolute urls untouched")
  func rewriteRemoteAssetUrlLeavesExternalAbsoluteUrlsUntouched() {
    #expect(rewriteRemoteAssetUrlForActiveServer(url: "https://cdn.example.com/cover.jpg", session: session(.GRIMMORY)) == "https://cdn.example.com/cover.jpg")
  }
  @Test func allAddressesFailRethrowsLastErrorInActivePrimaryBackupOrder() async {
    var attempts: [String] = []
    do {
      _ = try await runWithServerAddressFailover(baseUrl: primary, backupBaseUrl: backup, activeBaseUrl: active) { address -> String in
        attempts.append(address)
        throw NSError(domain: NSURLErrorDomain, code: URLError.cannotConnectToHost.rawValue,
                      userInfo: [NSLocalizedDescriptionKey: address])
      }
      Issue.record("Expected failure")
    } catch { #expect(error.localizedDescription == backup) }
    #expect(attempts == [active, primary, backup])
  }
  @Test func nonNetworkFailureAndCancellationStopImmediately() async {
    for error: any Error in [Unauthorized(), CancellationError()] {
      var attempts: [String] = []
      do {
        _ = try await runWithServerAddressFailover(baseUrl: primary, backupBaseUrl: backup, activeBaseUrl: nil) { address -> String in
          attempts.append(address); throw error
        }
        Issue.record("Expected failure")
      } catch { #expect(error is Unauthorized || error is CancellationError) }
      #expect(attempts == [primary])
    }
    #expect(throws: URLError.self) { try rethrowIfServerAddressUnreachable(URLError(.timedOut)) }
    #expect(throws: Never.self) { try rethrowIfServerAddressUnreachable(Unauthorized()) }
  }
  @Test func fixRound1CancelledRequestWrappingNetworkLossSkipsBackup() async {
    var attempts: [String] = []
    await #expect(throws: CancellationError.self) {
      try await runWithServerAddressFailover(baseUrl: primary, backupBaseUrl: backup, activeBaseUrl: nil) { address in
        attempts.append(address)
        if address == primary {
          throw URLError(.cancelled, userInfo: [NSUnderlyingErrorKey: URLError(.networkConnectionLost)])
        }
        return "ok"
      }
    }
    #expect(attempts == [primary])
  }
  @Test func candidatesDeduplicateAndSkipBlankOptionalsButKeepBlankPrimary() async {
    var attempts: [String] = []
    do {
      _ = try await runWithServerAddressFailover(baseUrl: "", backupBaseUrl: "  ", activeBaseUrl: "") { address -> String in
        attempts.append(address); throw URLError(.timedOut)
      }
    } catch {}
    #expect(attempts == [""])
    attempts = []
    do {
      _ = try await runWithServerAddressFailover(baseUrl: primary, backupBaseUrl: primary, activeBaseUrl: primary) { address -> String in
        attempts.append(address); throw URLError(.timedOut)
      }
    } catch {}
    #expect(attempts == [primary])
  }
  @Test func persistedAddressUsesNewestSessionAndSkipsUnneededSave() async throws {
    let initial = session()
    let store = AccessStore(initial)
    _ = try await runWithStoredSessionAddressFailover(sessionStore: store, session: initial, createApi: { $0 }) { _, _ in "ok" }
    #expect(store.saves.value.isEmpty)
    let inactive = initial.copy { $0.activeBaseUrl = nil }
    store.sessionFlow.set(inactive)
    let value = try await runWithStoredSessionAddressFailover(sessionStore: store, session: inactive, createApi: { $0 }) { api, candidate in
      #expect(candidate.activeBaseUrl == api)
      try await store.commit(inactive.copy { $0.accessToken = "renewed" }, replacing: inactive, rotated: true)
      return "ok"
    }
    #expect(value == "ok")
    #expect(store.sessionFlow.value?.accessToken == "renewed")
    #expect(store.sessionFlow.value?.activeBaseUrl == primary)
    store.error.update { $0 = TestError("save") }
    store.sessionFlow.set(inactive)
    await #expect(throws: TestError("save")) {
      try await runWithStoredSessionAddressFailover(sessionStore: store, session: inactive, createApi: { $0 }) { _, _ in "ok" }
    }
  }
  @Test func originCaseDefaultPortsUserInfoQueriesFragmentsAndPercentEscapes() {
    let s = session().copy { $0.baseUrl = "HTTPS://PRIMARY.EXAMPLE.COM:443/base/"; $0.activeBaseUrl = "http://Backup.Example.com:80/reader/" }
    #expect(rewriteRemoteAssetUrlForActiveServer(
      url: "https://user:pass@primary.example.com/base/a%20b%2Fc?title=x%20y%26z#part%20one", session: s) ==
      "http://user:pass@Backup.Example.com:80/reader/a%20b/c?title=x%20y&z#part%20one")
    #expect(rewriteRemoteAssetUrlForServerAddress(url: "https://primary.example.com/base", session: s, targetBaseUrl: backup) == backup + "/")
    #expect(rewriteRemoteAssetUrlForServerAddress(url: "https://primary.example.com/base/", session: s, targetBaseUrl: backup + "/other") == backup + "/other")
    #expect(rewriteRemoteAssetUrlForServerAddress(url: "https://primary.example.com/baseball", session: s, targetBaseUrl: backup + "/other") == backup + "/other/baseball")
    #expect(rewriteRemoteAssetUrlForServerAddress(url: "https://primary.example.com:444/cover", session: s, targetBaseUrl: backup) == "https://primary.example.com:444/cover")
  }
  @Test func rewriteGuardsAndInvalidURIsFallBack() {
    for value: String? in [nil, "", " \t", "/relative", "ftp://primary.example.com/a", "https://primary.example.com/bad path", "https://primary.example.com/%xz"] {
      #expect(rewriteRemoteAssetUrlForActiveServer(url: value, session: session()) == value)
    }
    let url = primary + "/cover"
    #expect(rewriteRemoteAssetUrlForActiveServer(url: url, session: nil) == url)
    for target: String? in [nil, " ", "https://bad host"] {
      #expect(rewriteRemoteAssetUrlForServerAddress(url: url, session: session(), targetBaseUrl: target) == url)
    }
  }
  @Test func knownPathsAreSourceSpecificAndWholeMatches() {
    for (source, path) in [(SourceType.KAVITA, "/api/Image/series-cover"), (.KAVITA, "/api/Image/chapter-cover"),
                           (.GRIMMORY, "/api/v1/media/book/12/thumbnail")] {
      let url = "https://old.example.com" + path
      #expect(rewriteRemoteAssetUrlForActiveServer(url: url, session: session(source)) == active + path)
      #expect(rewriteRemoteAssetUrlForActiveServer(url: url, session: session(.LOCAL)) == url)
      if source != .KAVITA {
        #expect(rewriteRemoteAssetUrlForActiveServer(url: url + "/extra", session: session(source)) == url + "/extra")
      }
    }
  }
}

extension RemoteServerAddressFailoverTest {
  @Test func lateAddressDoesNotRestoreSignedOutSession() async throws {
    let old = session().copy { $0.activeBaseUrl = nil }
    let store = AccessStore(old)
    try await runWithStoredSessionAddressFailover(sessionStore: store, session: old, createApi: { $0 }) { _, _ in
      try await store.clear()
    }
    #expect(store.sessionFlow.value == nil)
  }
}
