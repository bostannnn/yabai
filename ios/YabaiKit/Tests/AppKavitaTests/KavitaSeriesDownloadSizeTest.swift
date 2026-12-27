import CoreModel
import DataKavita
import DataRepository
import Foundation
import Synchronization
import Testing
@testable import AppKavita

private struct SizeAPI: StubKavitaApi {
  let request: @Sendable (String, String, String?) async throws -> Int64?

  func chapterSize(accessToken: String, chapterId: String, apiKey: String?) async throws -> Int64? {
    try await request(chapterId, accessToken, apiKey)
  }

  func refreshSession(refreshToken: String, accessToken: String?, apiKey: String?) async throws -> KavitaSession {
    .init(accessToken: "renewed", refreshToken: "renewed-refresh", apiKey: "renewed-key")
  }
}

struct KavitaSeriesDownloadSizeTest {
  private func issues(_ count: Int) -> [ReadableItem] {
    (0..<count).map { index in
      sampleItem(id: "item-\(index + 1)", format: .CBZ).copy { $0.remoteId = String(index + 1) }
    }
  }

  private func estimator(
    store: FakeStore = FakeStore(savedKavitaSession()), timeout: Duration = .seconds(6),
    request: @escaping @Sendable (String) async throws -> Int64?
  ) -> KavitaSeriesDownloadSize {
    let api = SizeAPI { id, _, _ in try await request(id) }
    return .init(factory: ClosureKavitaApiFactory { _ in api }, store: store, timeout: timeout)
  }

  @Test func remembersOnlyPositiveRepliesByItemID() async throws {
    let calls = Mutex<[String]>([])
    let sizes = estimator { id in
      let again = calls.withLock { list in
        let again = list.contains(id)
        list.append(id)
        return again
      }
      return id == "2" && !again ? nil : Int64(id)
    }
    #expect(try await sizes.of(issues(2)) == 2)
    #expect(try await sizes.of(issues(2)) == 3)
    #expect(try await sizes.of(Array(issues(2).dropFirst())) == 2)
    #expect(calls.withLock { $0.sorted() } == ["1","2","2"])
  }

  @Test func atLeastHalfMustAnswer() async throws {
    let sizes = estimator { id in id == "1" ? 11 : id == "2" ? 20 : nil }
    #expect(try await sizes.of(issues(4)) == 62)
    #expect(try await sizes.of(issues(5)) == nil)
    #expect(try await sizes.of([]) == nil)
    let unknown = issues(1)[0].copy { $0.id = "unknown"; $0.remoteId = nil }
    #expect(try await sizes.of([unknown]) == nil)
  }

  @Test func sixtyUsesAllChaptersFourAtATime() async throws {
    let counts = Mutex((active: 0, peak: 0, calls: 0))
    let sizes = estimator { _ in
      counts.withLock {
        $0.active += 1
        $0.calls += 1
        $0.peak = max($0.peak, $0.active)
      }
      defer { counts.withLock { $0.active -= 1 } }
      try await Task.sleep(for: .milliseconds(10))
      return 100
    }
    #expect(try await sizes.of(issues(60)) == 6_000)
    #expect(counts.withLock { $0.calls } == 60)
    #expect(counts.withLock { $0.peak } == 4)
  }

  @Test func longSeriesSamplesBothEndsAndScalesHalf() async throws {
    let calls = Mutex<[Int]>([])
    let sizes = estimator { id in
      calls.withLock { list in
        list.append(Int(id) ?? 0)
        return list.count <= 12 ? 50 : nil
      }
    }
    #expect(try await sizes.of(issues(231)) == 11_550)
    #expect(calls.withLock { $0.sorted() } == Array(stride(from: 1, through: 231, by: 10)))
  }

  @Test func serverErrorsMayBeRetried() async throws {
    let online = Mutex(false)
    let sizes = estimator { _ in
      guard online.withLock({ $0 }) else { throw URLError(.notConnectedToInternet) }
      return 40
    }
    #expect(try await sizes.of(issues(3)) == nil)
    online.withLock { $0 = true }
    #expect(try await sizes.of(issues(3)) == 120)
  }

  @Test func oneDeadlineKeepsTimelyReplies() async throws {
    let counts = Mutex((started: 0, stopped: 0))
    let sizes = estimator(timeout: .milliseconds(600)) { _ in
      let number = counts.withLock { $0.started += 1; return $0.started }
      if number <= 4 {
        try await Task.sleep(for: .milliseconds(100))
        return 100
      }
      defer { counts.withLock { $0.stopped += 1 } }
      try await Task.sleep(for: .seconds(30))
      return 999
    }
    #expect(try await sizes.of(issues(8)) == 800)
    #expect(counts.withLock { $0.stopped } == 4)
  }

  @Test func closingDialogStopsActiveRequestsAndDropsQueuedOnes() async throws {
    let counts = Mutex((started: 0, stopped: 0))
    let sizes = estimator { _ in
      counts.withLock { $0.started += 1 }
      defer { counts.withLock { $0.stopped += 1 } }
      try await Task.sleep(for: .seconds(30))
      return 10
    }
    let task = Task { try await sizes.of(issues(20)) }
    let deadline = ContinuousClock.now.advanced(by: .seconds(3))
    while counts.withLock({ $0.started }) < 4 && ContinuousClock.now < deadline {
      try await Task.sleep(for: .milliseconds(5))
    }
    task.cancel()
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(counts.withLock { $0.started } == 4)
    #expect(counts.withLock { $0.stopped } == 4)
  }

  @Test func backupAddressAndRenewedCredentials() async throws {
    let session = savedKavitaSession().copy { $0.backupBaseUrl = "https://backup.example" }
    let store = FakeStore(session)
    let calls = Mutex<[String]>([])
    let factory = ClosureKavitaApiFactory { address in
      SizeAPI { _, token, key in
        let renewed = token == "renewed" && key == "renewed-key"
        let initial = token == session.accessToken && key == session.apiKey
        calls.withLock { $0.append(address + (renewed ? "/renewed" : initial ? "/initial" : "/unexpected")) }
        if address == session.baseUrl { throw URLError(.cannotConnectToHost) }
        if token == session.accessToken { throw KavitaUnauthorizedException() }
        return 47
      }
    }
    let sizes = KavitaSeriesDownloadSize(factory: factory, store: store)
    #expect(try await sizes.of(issues(1)) == 47)
    #expect(calls.withLock { $0 } == [session.baseUrl + "/initial", "https://backup.example/initial",
                                     "https://backup.example/renewed"])
    #expect(store.sessionFlow.value?.activeBaseUrl == session.backupBaseUrl)
    #expect(store.sessionFlow.value?.accessToken == "renewed")
  }

  @Test func cacheIsPerServerAndAccount() async throws {
    let session = savedKavitaSession()
    let store = FakeStore(session)
    let calls = Mutex<Int64>(0)
    let sizes = estimator(store: store) { _ in calls.withLock { $0 += 1; return $0 } }
    #expect(try await sizes.of(issues(1)) == 1)
    try await store.save(session: session.copy { $0.baseUrl = "https://other.example" })
    #expect(try await sizes.of(issues(1)) == 2)
    try await store.save(session: session)
    #expect(try await sizes.of(issues(1)) == 1)
    #expect(calls.withLock { $0 } == 2)
    try await store.save(session: session.copy { $0.username = "other" })
    #expect(try await sizes.of(issues(1)) == 3)
  }

  @Test func requestCancellationRethrownWhileCallerActive() async {
    let sizes = estimator { _ in throw CancellationError() }
    await #expect(throws: CancellationError.self) { try await sizes.of(issues(1)) }
  }

  @Test func overflowingTotalIsUnknown() async throws {
    let sizes = estimator { _ in Int64.max }
    #expect(try await sizes.of(issues(1)) == Int64.max)
    #expect(try await sizes.of(issues(2)) == nil)
  }

  @Test func onlyKavitaBatchesAskForSize() async throws {
    let calls = Mutex(0)
    let sizes = estimator { _ in calls.withLock { $0 += 1 }; throw URLError(.notConnectedToInternet) }
    let issue = issues(1)[0]
    let book = issue.copy { $0.sourceType = .GRIMMORY; $0.format = .EPUB }
    for items in [[], [book], [book.copy { $0.sourceType = .LOCAL }], [issue, book]] {
      #expect(try await sizes.of(items) == nil)
    }
    #expect(calls.withLock { $0 } == 0)
    #expect(try await sizes.of([issue]) == nil)
    #expect(calls.withLock { $0 } == 1)
  }
}
