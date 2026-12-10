import CoreModel
import Foundation
import Synchronization
import Testing
@testable import FeatureReaderComics

struct DownloadedRemoteComicEntryCacheCoordinatorTest {
  @Test("empty cached entry list is refreshed from archive") func emptyRefresh() async throws {
    let cache = DownloadedRemoteComicArchiveEntryCache(), count = Mutex(0)
    let coordinator = DownloadedRemoteComicEntryCacheCoordinator(archiveEntryCache: cache)
    cache.put(itemId: "comic-1", entryNames: [])
    let result = try await coordinator.entryNamesFor(itemId: "comic-1") {
      count.withLock { $0 += 1 }; return ["recovered-page"]
    }
    #expect(result == ["recovered-page"]); #expect(cache.get(itemId: "comic-1") == ["recovered-page"])
    #expect(count.withLock { $0 } == 1)
  }
  @Test("stale in-flight entry load is discarded after invalidation") func staleLoad() async throws {
    let cache = DownloadedRemoteComicArchiveEntryCache(), count = Mutex(0), started = RemoteGate(), release = RemoteGate()
    let coordinator = DownloadedRemoteComicEntryCacheCoordinator(archiveEntryCache: cache)
    let task = Task {
      try await coordinator.entryNamesFor(itemId: "comic-1") {
        let n = count.withLock { $0 += 1; return $0 }
        if n == 1 { await started.release(); await release.wait(); return ["stale-page"] }
        return ["fresh-page"]
      }
    }
    await started.wait(); coordinator.invalidate(itemId: "comic-1"); await release.release()
    #expect(try await task.value == ["fresh-page"])
    #expect(cache.get(itemId: "comic-1") == ["fresh-page"]); #expect(count.withLock { $0 } == 2)
  }
}
struct AddedDownloadedComicInvalidationTests {
  @Test("added: invalidation listeners run in registration order outside the lock") func listenerOrder() {
    let dispatcher = DownloadedRemoteComicCacheInvalidationDispatcher(), calls = Mutex<[String]>([])
    dispatcher.register { item in
      calls.withLock { $0.append("first:" + item) }
      dispatcher.register { item in calls.withLock { $0.append("third:" + item) } }
    }
    dispatcher.register { item in calls.withLock { $0.append("second:" + item) } }
    dispatcher.invalidate(itemId: "a")
    #expect(calls.withLock { $0 } == ["first:a", "second:a"])
    dispatcher.invalidate(itemId: "b")
    #expect(calls.withLock { $0 } == ["first:a", "second:a", "first:b", "second:b", "third:b"])
  }
  @Test("added: invalidation streams are per-item, bounded at 16, and do not replay") func streams() async {
    let dispatcher = DownloadedRemoteComicCacheInvalidationDispatcher()
    dispatcher.invalidate(itemId: "a")
    let stream = dispatcher.observeInvalidations(itemId: "a")
    // Buffered values are delivered even before a task checks cancellation. With no replay and only
    // another item's event there is no value, so cancellation ends this pending next().
    dispatcher.invalidate(itemId: "b")
    let empty = Task { var iterator = stream.makeAsyncIterator(); return await iterator.next() != nil }
    empty.cancel()
    #expect(await empty.value == false)
    let bounded = dispatcher.observeInvalidations(itemId: "a")
    for _ in 0..<20 { dispatcher.invalidate(itemId: "a") }
    var iterator = bounded.makeAsyncIterator()
    for _ in 0..<16 { let value: Void? = await iterator.next(); #expect(value != nil) }
    let tail = Task { var iterator = bounded.makeAsyncIterator(); return await iterator.next() != nil }
    tail.cancel(); #expect(await tail.value == false)
    let live = dispatcher.observeInvalidations(itemId: "a")
    dispatcher.invalidate(itemId: "a")
    var liveIterator = live.makeAsyncIterator()
    let value: Void? = await liveIterator.next(); #expect(value != nil)
  }
  @Test("added: populated downloaded entry cache avoids another archive load") func cacheHit() async throws {
    let cache = DownloadedRemoteComicArchiveEntryCache(), calls = Mutex(0)
    let coordinator = DownloadedRemoteComicEntryCacheCoordinator(archiveEntryCache: cache)
    cache.put(itemId: "x", entryNames: ["1.png"])
    #expect(try await coordinator.entryNamesFor(itemId: "x") { calls.withLock { $0 += 1 }; return [] } == ["1.png"])
    #expect(calls.withLock { $0 } == 0)
    coordinator.invalidate(itemId: "x"); #expect(cache.get(itemId: "x") == nil)
  }
}
