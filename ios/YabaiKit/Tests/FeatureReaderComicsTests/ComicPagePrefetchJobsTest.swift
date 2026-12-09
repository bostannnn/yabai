import CoreCommon
import Foundation
import Synchronization
import Testing
@testable import FeatureReaderComics

struct ComicPagePrefetchJobsTest {
  @Test("loads the targets in window order and skips cached pages") func loadsTargetsInWindowOrder() async {
    let jobs = ComicPagePrefetchJobs(scope: TaskScope())
    let first = RemoteGate(), second = RemoteGate()
    let started = Mutex<[String]>([])
    var visited: [String] = []
    jobs.retarget(targets: [
      ("p2", { started.withLock { $0.append("p2") }; await first.release() }),
      ("p3", { Issue.record("Cached page started") }),
      ("p1", { started.withLock { $0.append("p1") }; await second.release() })
    ], isCached: { visited.append($0); return $0 == "p3" })
    await first.wait(); await second.wait()
    #expect(visited == ["p2", "p3", "p1"])
    #expect(Set(started.withLock { $0 }) == ["p2", "p1"])
    jobs.cancelAll()
  }
  @Test("retargeting cancels pages outside the new window and keeps the ones inside") func retargeting() async {
    let jobs = ComicPagePrefetchJobs(scope: TaskScope())
    let a = ComicAsyncSemaphore(permits: 0), b = ComicAsyncSemaphore(permits: 0), c = ComicAsyncSemaphore(permits: 0)
    let doneA = RemoteGate(), doneB = RemoteGate(), doneC = RemoteGate()
    let cancelled = Mutex<[String]>([]), finished = Mutex<[String]>([]), again = Mutex(0)
    jobs.retarget(targets: [
      ("p1", { do { try await a.acquire(); finished.withLock { $0.append("p1") } } catch { cancelled.withLock { $0.append("p1") } }; await doneA.release() }),
      ("p2", { try await b.acquire(); finished.withLock { $0.append("p2") }; await doneB.release() })
    ], isCached: { _ in false })
    while a.queuedWaiterCount < 1 || b.queuedWaiterCount < 1 { await Task.yield() }
    jobs.retarget(targets: [
      ("p2", { again.withLock { $0 += 1 } }),
      ("p3", { try await c.acquire(); finished.withLock { $0.append("p3") }; await doneC.release() })
    ], isCached: { _ in false })
    b.release(); c.release()
    await doneA.wait(); await doneB.wait(); await doneC.wait()
    #expect(cancelled.withLock { $0 } == ["p1"])
    #expect(again.withLock { $0 } == 0)
    #expect(Set(finished.withLock { $0 }) == ["p2", "p3"])
    jobs.cancelAll()
  }
  @Test("cancelWhere stops only the matching pages") func cancelWhere() async {
    let jobs = ComicPagePrefetchJobs(scope: TaskScope()), gate = ComicAsyncSemaphore(permits: 0)
    let finished = Mutex<[String]>([]), aDone = RemoteGate(), bDone = RemoteGate()
    jobs.retarget(targets: [
      ("a::1", { do { try await gate.acquire(); finished.withLock { $0.append("a::1") } } catch {}; await aDone.release() }),
      ("b::1", { try await gate.acquire(); finished.withLock { $0.append("b::1") }; await bDone.release() })
    ], isCached: { _ in false })
    while gate.queuedWaiterCount < 2 { await Task.yield() }
    jobs.cancelWhere { $0.hasPrefix("a::") }; gate.release()
    await aDone.wait(); await bDone.wait()
    #expect(finished.withLock { $0 } == ["b::1"])
    jobs.cancelAll()
  }
  @Test("added: semaphore FIFO cancelled waiter and returned permits") func semaphore() async throws {
    let semaphore = ComicAsyncSemaphore(permits: 1), order = Mutex<[Int]>([])
    try await semaphore.acquire()
    let first = Task { try await semaphore.withPermit { order.withLock { $0.append(1) } } }
    while semaphore.queuedWaiterCount < 1 { await Task.yield() }
    let cancelled = Task { try await semaphore.withPermit { order.withLock { $0.append(2) } } }
    while semaphore.queuedWaiterCount < 2 { await Task.yield() }
    let last = Task { try await semaphore.withPermit { order.withLock { $0.append(3) } } }
    while semaphore.queuedWaiterCount < 3 { await Task.yield() }
    cancelled.cancel()
    do { try await cancelled.value; Issue.record("Expected cancellation") } catch { #expect(error is CancellationError) }
    #expect(semaphore.queuedWaiterCount == 2)
    semaphore.release(); try await first.value; try await last.value
    #expect(order.withLock { $0 } == [1, 3])
    try await semaphore.withPermit { () }
  }
}
