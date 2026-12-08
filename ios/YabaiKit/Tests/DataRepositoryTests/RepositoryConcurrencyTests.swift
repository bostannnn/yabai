import CoreModel
import DataRepository
import DataStump
import Synchronization
import Testing

struct RepositoryConcurrencyTests {
  @Test(
    "bounded fetch restores input order after later entries finish first", .timeLimit(.minutes(1)))
  func boundedFetchOrderAndLimit() async throws {
    let probe = FetchProbe(total: 9, bound: 3)
    let messages = Recorder<[(String, Float)]>([])
    let result = try await fetchSeriesEntriesWithProgress(
      sourceLabel: "Kavita", series: Array(0..<9),
      onProgress: { message, fraction in messages.update { $0.append((message, fraction)) } },
      detailRequestConcurrency: 3
    ) { index in
      await probe.fetch(index)
      return [index * 2, index * 2 + 1]
    }
    #expect(result == Array(0..<18))
    let snapshot = await probe.snapshot()
    #expect(snapshot.maximum == 3)
    #expect(snapshot.completed.last == 0)
    #expect(snapshot.active == 0)
    #expect(messages.value.first?.0 == "Loading Kavita series 0/9...")
    let finalFraction = min(Float(0.2) + (Float(0.65) * 9 / 9), 0.85)
    #expect(
      messages.value.contains { $0.0 == "Loading Kavita series 9/9..." && $0.1 == finalFraction })
    #expect(messages.value.allSatisfy { $0.1 >= 0.2 && $0.1 <= 0.85 })
  }

  @Test("serial fetch reports exact threshold counts and Float fractions")
  func exactProgressCounts() async throws {
    let reports = Recorder<[(String, Float)]>([])
    let _: [Int] = try await fetchSeriesEntriesWithProgress(
      sourceLabel: "Stump", series: Array(0..<10),
      onProgress: { message, fraction in reports.update { $0.append((message, fraction)) } },
      detailRequestConcurrency: 1, progressSteps: 5
    ) { [$0] }
    let expectedCounts = [0, 1, 3, 5, 7, 9, 10]
    #expect(reports.value.map(\.0) == expectedCounts.map { "Loading Stump series \($0)/10..." })
    #expect(
      reports.value.map(\.1)
        == expectedCounts.map { min(Float(0.2) + (Float(0.65) * Float($0) / 10), 0.85) })
  }

  @Test("first failed child cancels siblings and escapes unchanged", .timeLimit(.minutes(1)))
  func failureCancelsSiblings() async throws {
    let probe = FailureProbe()
    do {
      let _: [Int] = try await fetchSeriesEntriesWithProgress(
        sourceLabel: "Kavita", series: [0, 1, 2, 3],
        onProgress: { _, _ in }, detailRequestConcurrency: 3
      ) { index in
        await probe.started(index)
        if index == 0 {
          await probe.waitForThree()
          throw TestError("first failure")
        }
        do { try await Task.sleep(for: .seconds(30)) } catch {
          await probe.cancelled(index)
          throw error
        }
        return [index]
      }
      Issue.record("Expected failure")
    } catch let error as TestError { #expect(error.message == "first failure") }
    let state = await probe.snapshot()
    #expect(Set(state.started) == [0, 1, 2])
    #expect(Set(state.cancelled) == [1, 2])
  }

  @Test("caller cancellation cancels all in-flight fetches", .timeLimit(.minutes(1)))
  func callerCancellation() async throws {
    let probe = FailureProbe()
    let task = Task {
      try await fetchSeriesEntriesWithProgress(
        sourceLabel: "Kavita", series: [0, 1, 2, 3],
        onProgress: { _, _ in }, detailRequestConcurrency: 3
      ) { index -> [Int] in
        await probe.started(index)
        do { try await Task.sleep(for: .seconds(30)) } catch {
          await probe.cancelled(index)
          throw error
        }
        return [index]
      }
    }
    await probe.waitForThree()
    task.cancel()
    await #expect(throws: CancellationError.self) { try await task.value }
    let state = await probe.snapshot()
    #expect(Set(state.started) == [0, 1, 2])
    #expect(Set(state.cancelled) == [0, 1, 2])
  }

  @Test(
    "Stump partial recovery keeps series order and the six-request bound", .timeLimit(.minutes(1)))
  func stumpOrderAndLimit() async throws {
    let probe = FetchProbe(total: 9, bound: 6)
    let api = PartialFetchApi(
      series: { _ in (0..<9).map { stumpSeries(String($0)) } },
      detail: { series in
        let index = try #require(Int(series.id))
        await probe.fetch(index)
        if index == 0 || index == 3 { throw TestError("failed \(index)") }
        return StumpSeriesDetailResult(
          entries: [stumpEntry(series.id, series.id, reset: true)],
          errors: [StumpGraphQlErrorDetail(message: "incomplete \(index)")])
      })
    let result = try await fetchStumpCatalogWithPartialSeriesRecovery(
      api: api, accessToken: "token",
      libraries: [stumpLibrary("library-1")], remoteCatalogWriter: RecordingCatalogWriter(),
      onProgress: { _, _ in })
    #expect(result.fetch.entries.map { $0.item.remoteId } == ["1", "2", "4", "5", "6", "7", "8"])
    #expect(result.warning?.firstFailureMessage == "failed 0")
    #expect(result.warning?.firstGraphQlMessage == "incomplete 1")
    #expect(result.warning?.failedSeriesCount == 2)
    #expect(result.warning?.incompleteSeriesCount == 7)
    #expect(result.warning?.affectedSeriesCount == 9)
    #expect(result.fetch.entries.allSatisfy { !$0.isExplicitUnreadReset })
    #expect(await probe.snapshot().maximum == 6)
  }

  @Test(
    "Stump unauthorized and cancellation fail the entire fetch and cancel siblings",
    .timeLimit(.minutes(1)))
  func stumpFatalErrors() async throws {
    for unauthorized in [true, false] {
      let probe = FailureProbe()
      let writer = RecordingCatalogWriter()
      let api = PartialFetchApi(
        series: { _ in (0..<3).map { stumpSeries(String($0)) } },
        detail: { series in
          let index = try #require(Int(series.id))
          await probe.started(index)
          if index == 0 {
            await probe.waitForThree()
            if unauthorized { throw StumpUnauthorizedException() }
            throw CancellationError()
          }
          do { try await Task.sleep(for: .seconds(30)) } catch {
            await probe.cancelled(index)
            throw error
          }
          return StumpSeriesDetailResult(entries: [])
        })
      do {
        _ = try await fetchStumpCatalogWithPartialSeriesRecovery(
          api: api, accessToken: "token",
          libraries: [stumpLibrary("library-1")], remoteCatalogWriter: writer,
          onProgress: { _, _ in })
        Issue.record("Expected fatal error")
      } catch {
        #expect(unauthorized ? error is StumpUnauthorizedException : error is CancellationError)
      }
      #expect(Set(await probe.snapshot().cancelled) == [1, 2])
      #expect(writer.state.value.itemReads.isEmpty)
    }
  }

  @Test("invalid concurrency and zero progress steps throw without trapping")
  func invalidArguments() async throws {
    await #expect(throws: RemoteSeriesConcurrencyError.self) {
      try await fetchSeriesEntriesWithProgress(
        sourceLabel: "x", series: [1], onProgress: { _, _ in },
        detailRequestConcurrency: 0
      ) { [$0] }
    }
    let empty: [Int] = try await fetchSeriesEntriesWithProgress(
      sourceLabel: "x", series: [Int](),
      onProgress: { _, _ in }, detailRequestConcurrency: 0
    ) { [$0] }
    #expect(empty.isEmpty)
    let reported = Atomic<Int>(0)
    #expect(
      try !shouldReportSeriesProgress(
        completed: 0, total: 10, reportedSeriesCount: reported, progressSteps: 0))
    #expect(
      try !shouldReportSeriesProgress(
        completed: 1, total: 0, reportedSeriesCount: reported, progressSteps: 0))
    #expect(throws: RemoteProgressStepsError.self) {
      try shouldReportSeriesProgress(
        completed: 1, total: 10, reportedSeriesCount: reported, progressSteps: 0)
    }
    #expect(
      try shouldReportSeriesProgress(
        completed: 10, total: 10, reportedSeriesCount: reported, progressSteps: 0))
    #expect(
      try shouldReportSeriesProgress(
        completed: 1, total: 10, reportedSeriesCount: reported, progressSteps: -1))
  }
}

private actor FetchProbe {
  let total: Int
  let bound: Int
  var active = 0
  var maximum = 0
  var started = 0
  var completed: [Int] = []
  var firstWave: [CheckedContinuation<Void, Never>] = []
  var first: CheckedContinuation<Void, Never>?
  init(total: Int, bound: Int) {
    self.total = total
    self.bound = bound
  }
  func fetch(_ index: Int) async {
    active += 1
    maximum = max(maximum, active)
    started += 1
    if started == bound {
      let waiters = firstWave
      firstWave = []
      waiters.forEach { $0.resume() }
    } else if started < bound {
      await withCheckedContinuation { firstWave.append($0) }
    }
    if index == 0 && started < total {
      await withCheckedContinuation { first = $0 }
    } else if started == total {
      first?.resume()
      first = nil
    }
    completed.append(index)
    active -= 1
  }
  func snapshot() -> (maximum: Int, completed: [Int], active: Int) { (maximum, completed, active) }
}
private actor FailureProbe {
  var starts: [Int] = []
  var cancellations: [Int] = []
  var waiters: [CheckedContinuation<Void, Never>] = []
  func started(_ index: Int) {
    starts.append(index)
    if starts.count >= 3 {
      let pending = waiters
      waiters = []
      pending.forEach { $0.resume() }
    }
  }
  func waitForThree() async {
    if starts.count >= 3 { return }
    await withCheckedContinuation { waiters.append($0) }
  }
  func cancelled(_ index: Int) { cancellations.append(index) }
  func snapshot() -> (started: [Int], cancelled: [Int]) { (starts, cancellations) }
}
