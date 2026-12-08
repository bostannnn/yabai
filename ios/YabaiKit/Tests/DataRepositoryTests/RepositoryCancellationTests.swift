import CoreDatabase
import CoreModel
import DataRepository
import DataStump
import Testing

struct RepositoryCancellationTests {
  @Test("cancelled parent throws after both series children return normally", .timeLimit(.minutes(1)))
  func cancelledParentWithSuccessfulChildren() async {
    let gate = SuccessfulFetchGate(expectedArrivals: 2)
    let completed = Recorder<[String]>([])
    let task = Task {
      try await fetchSeriesEntriesWithProgress(
        sourceLabel: "Kavita", series: ["one", "two"],
        onProgress: { _, _ in }, detailRequestConcurrency: 2
      ) { id in
        await gate.arriveAndWait()
        completed.update { $0.append(id) }
        return [id]
      }
    }
    await gate.waitForAllArrivals()
    task.cancel()
    await gate.release()
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(completed.value.sorted() == ["one", "two"])
  }

  @Test("cancelled Stump fetch throws after both detail children return normally", .timeLimit(.minutes(1)))
  func cancelledStumpWithSuccessfulChildren() async {
    let gate = SuccessfulFetchGate(expectedArrivals: 2)
    let completed = Recorder<[String]>([])
    let writer = RecordingCatalogWriter()
    let api = PartialFetchApi(
      series: { _ in [stumpSeries("one"), stumpSeries("two")] },
      detail: { series in
        await gate.arriveAndWait()
        completed.update { $0.append(series.id) }
        return StumpSeriesDetailResult(entries: [stumpEntry(series.id, series.id)])
      })
    let task = Task {
      try await fetchStumpCatalogWithPartialSeriesRecovery(
        api: api, accessToken: "token", libraries: [stumpLibrary("library-1")],
        remoteCatalogWriter: writer, onProgress: { _, _ in })
    }
    await gate.waitForAllArrivals()
    task.cancel()
    await gate.release()
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(completed.value.sorted() == ["one", "two"])
    #expect(writer.state.value.itemReads.isEmpty)
  }

  @Test("cancelled Stump fetch throws after cached entries return normally", .timeLimit(.minutes(1)))
  func cancelledStumpDuringCacheRecovery() async {
    let gate = SuccessfulFetchGate(expectedArrivals: 1)
    let completed = Recorder(false)
    let writer = GatedCatalogWriter {
      await gate.arriveAndWait()
      completed.update { $0 = true }
      return [stumpItem("cached", "one")]
    }
    let api = PartialFetchApi(
      series: { _ in [stumpSeries("one")] },
      detail: { _ in throw TestError("detail failed") })
    let task = Task {
      try await fetchStumpCatalogWithPartialSeriesRecovery(
        api: api, accessToken: "token", libraries: [stumpLibrary("library-1")],
        remoteCatalogWriter: writer, onProgress: { _, _ in })
    }
    await gate.waitForAllArrivals()
    task.cancel()
    await gate.release()
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(completed.value)
  }

  @Test("cancelled parent cannot return an empty series result", .timeLimit(.minutes(1)))
  func cancelledParentWithEmptySeries() async {
    let gate = SuccessfulFetchGate(expectedArrivals: 1)
    let task = Task {
      await gate.arriveAndWait()
      return try await fetchSeriesEntriesWithProgress(
        sourceLabel: "Kavita", series: [String](), onProgress: { _, _ in }
      ) { id in
        Issue.record("Empty series must not fetch details")
        return [id]
      }
    }
    await gate.waitForAllArrivals()
    task.cancel()
    await gate.release()
    await #expect(throws: CancellationError.self) { try await task.value }
  }

  @Test("cancelled Stump fetch throws when the library returns no series", .timeLimit(.minutes(1)))
  func cancelledStumpWithEmptySeries() async {
    let gate = SuccessfulFetchGate(expectedArrivals: 1)
    let api = PartialFetchApi(
      series: { _ in
        await gate.arriveAndWait()
        return []
      },
      detail: { _ in
        Issue.record("Empty series must not fetch details")
        return StumpSeriesDetailResult(entries: [])
      })
    let task = Task {
      try await fetchStumpCatalogWithPartialSeriesRecovery(
        api: api, accessToken: "token", libraries: [stumpLibrary("library-1")],
        remoteCatalogWriter: RecordingCatalogWriter(), onProgress: { _, _ in })
    }
    await gate.waitForAllArrivals()
    task.cancel()
    await gate.release()
    await #expect(throws: CancellationError.self) { try await task.value }
  }
}

// Continuations intentionally ignore cancellation, modeling requests that finish normally after
// cancellation. The test only cancels once every expected operation is waiting at the gate.
private actor SuccessfulFetchGate {
  let expectedArrivals: Int
  var arrivals = 0
  var arrivalWaiter: CheckedContinuation<Void, Never>?
  var operations: [CheckedContinuation<Void, Never>] = []

  init(expectedArrivals: Int) { self.expectedArrivals = expectedArrivals }

  func arriveAndWait() async {
    await withCheckedContinuation { continuation in
      operations.append(continuation)
      arrivals += 1
      if arrivals == expectedArrivals {
        arrivalWaiter?.resume()
        arrivalWaiter = nil
      }
    }
  }

  func waitForAllArrivals() async {
    if arrivals == expectedArrivals { return }
    await withCheckedContinuation { arrivalWaiter = $0 }
  }

  func release() {
    let pending = operations
    operations = []
    pending.forEach { $0.resume() }
  }
}

private struct GatedCatalogWriter: RemoteCatalogWriter {
  var read: @Sendable () async -> [ReadableItem]

  func getItemsForSourceType(sourceType: SourceType) async throws -> [ReadableItem] {
    #expect(sourceType == .STUMP)
    return await read()
  }

  func replaceSourceCatalog(
    sourceType: SourceType, libraries: [LibraryEntity], items: [ReadableItemEntity],
    syncGroups: [RemoteCatalogSyncGroupEntity]
  ) async throws {
    Issue.record("Unexpected catalog write during fetch")
  }

  func applySourceCatalogDelta(delta: RemoteCatalogDelta) async throws {
    Issue.record("Unexpected catalog write during fetch")
  }
}
