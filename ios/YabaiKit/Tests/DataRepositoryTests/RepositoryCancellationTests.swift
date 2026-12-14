import CoreDatabase
import CoreModel
import DataRepository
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
