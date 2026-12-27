import Testing

@testable import FeatureReaderCore

@MainActor private final class CountingLink: ReaderDisplayLink {
  var isPaused = false
}

@MainActor struct ReaderDisplayLinkFrameClockTest {
  @Test func oneLinkAcrossFrames() async throws {
    var links: [CountingLink] = []
    let waiter = DisplayLinkWaiter { _ in
      let link = CountingLink()
      links.append(link)
      return link
    }
    #expect(links.isEmpty)
    for frame in 1...60 {
      let task = Task.immediate { try await waiter.next() }
      let link = try #require(links.last)
      #expect(!link.isPaused)
      waiter.tick(timestamp: Double(frame) / 64)
      #expect(try await task.value == Int64(frame) * 15_625_000)
      #expect(link.isPaused)
    }
    #expect(links.count == 1)
  }

  @Test func cancellationLeavesOtherWaitersOnTheSameFrame() async throws {
    let link = CountingLink()
    let waiter = DisplayLinkWaiter { _ in link }
    let first = Task.immediate { try await waiter.next() }
    let cancelled = Task.immediate { try await waiter.next() }
    let last = Task.immediate { try await waiter.next() }
    cancelled.cancel()
    await #expect(throws: CancellationError.self) { try await cancelled.value }
    #expect(!link.isPaused)
    waiter.tick(timestamp: 2.5)
    #expect(try await first.value == 2_500_000_000)
    #expect(try await last.value == 2_500_000_000)
    #expect(link.isPaused)
  }

  @Test func cancellingLastWaiterPausesUntilNextRequest() async throws {
    let link = CountingLink()
    let waiter = DisplayLinkWaiter { _ in link }
    let cancelled = Task.immediate { try await waiter.next() }
    cancelled.cancel()
    await #expect(throws: CancellationError.self) { try await cancelled.value }
    #expect(link.isPaused)
    let next = Task.immediate { try await waiter.next() }
    #expect(!link.isPaused)
    waiter.tick(timestamp: 3)
    #expect(try await next.value == 3_000_000_000)
    #expect(link.isPaused)
  }
}
