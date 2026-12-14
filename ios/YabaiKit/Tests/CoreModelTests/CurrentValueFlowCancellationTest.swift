import CoreModel
import Foundation
import Synchronization
import Testing

/// AsyncThrowingStream runs `onTermination` under its own lock, and `CurrentValueFlow.update`
/// yields under the flow's lock. A collector cancelled during an update used to deadlock the two
/// (found by slice 18: `TranslationSession` cancels its collector while the service updates).
@Suite struct CurrentValueFlowCancellationTest {
  @Test(.timeLimit(.minutes(1)))
  func cancellingACollectorDuringUpdatesDoesNotDeadlock() async throws {
    for round in 0..<200 {
      let flow = CurrentValueFlow(0)
      let listening = Atomic<Int>(0)
      let collectors = (0..<8).map { _ in
        Task.detached {
          var first = true
          for try await _ in flow where first {
            first = false
            listening.add(1, ordering: .relaxed)
          }
        }
      }
      // Every collector is suspended in the stream before the storm starts.
      while listening.load(ordering: .relaxed) < collectors.count { await Task.yield() }
      let updater = Task.detached {
        for value in 1...2_000 { flow.set(round * 10_000 + value) }
      }
      let canceller = Task.detached {
        for collector in collectors { collector.cancel() }
      }
      await canceller.value
      await updater.value
      for collector in collectors { _ = await collector.result }
    }
  }

  @Test func anEndedCollectorIsDroppedAndLaterCollectorsStillReceive() async throws {
    let flow = CurrentValueFlow(0)
    var ended = flow.makeAsyncIterator()
    #expect(try await ended.next() == 0)
    ended = flow.makeAsyncIterator()  // the first stream ends when its iterator is released
    flow.set(1)
    flow.set(2)
    var later = flow.makeAsyncIterator()
    #expect(try await later.next() == 2)
    flow.set(3)
    #expect(try await later.next() == 3)
    #expect(try await ended.next() == 3)  // conflated to the newest value
  }
}
