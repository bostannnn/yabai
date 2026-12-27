import SwiftUI
import Testing

@testable import YabaiUI

@MainActor struct LatestValueTests {
  private final class Seen { var pairs: [[Int]] = [] }

  private func settle() async {
    await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
  }

  @Test func aValueSwiftUIDroppedArrivesOnce() async {
    let last = LatestValue<Int>()
    let seen = Seen()
    for value in [1, 2, 3] { last.expect(value, initial: true) { seen.pairs.append([$0, $1]) } }
    last.deliver(1)
    await settle()
    #expect(seen.pairs == [[1, 1], [1, 3]])
    last.deliver(3)
    #expect(seen.pairs.count == 2)
  }

  @Test func theFirstValueIsSilentUnlessAskedFor() async {
    let last = LatestValue<Int>()
    let seen = Seen()
    last.expect(1, initial: false) { seen.pairs.append([$0, $1]) }
    await settle()
    #expect(seen.pairs.isEmpty)
    last.expect(2, initial: false) { seen.pairs.append([$0, $1]) }
    await settle()
    #expect(seen.pairs == [[1, 2]])
  }
}

@MainActor struct LatestWorkTests {
  private final class Seen { var steps: [String] = [] }

  @Test func workStartsAtOnceAndGivesWayToTheNext() async {
    let work = LatestWork<Int>()
    let seen = Seen()
    func step(_ name: String) -> @MainActor () async -> Void {
      {
        seen.steps.append(name)
        await Task.yield()
        if !Task.isCancelled { seen.steps.append(name + " done") }
      }
    }
    work.start(step("hidden"))
    #expect(seen.steps.isEmpty)
    work.appear(step("a"))
    #expect(seen.steps == ["a"])
    work.start(step("b"))
    #expect(seen.steps == ["a", "b"])
    for _ in 0..<10 { await Task.yield() }
    #expect(seen.steps == ["a", "b", "b done"])
    work.appear(step("c"))
    work.disappear()
    for _ in 0..<10 { await Task.yield() }
    #expect(seen.steps == ["a", "b", "b done", "c"])
  }
}

#if os(macOS)
import AppKit

/// SwiftUI hands `onChange` and `.task(id:)` only a few values a frame. Five changes in one frame go past that: with
/// SwiftUI's own calls this ends at the third.
@MainActor struct AppLatestBurstTests {
  @MainActor final class Seen { var change = 0; var work = 0; var start: (() -> Void)? }

  private struct Probe: View {
    let seen: Seen
    @State private var value = 0
    var body: some View {
      Text("\(value)").frame(width: 100, height: 20)
        .onAppear { seen.start = { value = 1 } }
        .onLatest(of: value, initial: true) { _, new in
          seen.change = new
          if (1..<5).contains(new) { value = new + 1 }
        }
        .task(latest: value) { [value] in seen.work = value }
    }
  }

  @Test func theLastOfSeveralChangesInOneFrameArrives() async throws {
    let seen = Seen()
    let host = NSHostingView(rootView: Probe(seen: seen))
    let frame = CGRect(x: 0, y: 0, width: 100, height: 20)
    let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    window.orderFront(nil)
    defer { window.orderOut(nil); window.contentView = nil }
    // A busy Mac may take seconds over a frame. A value that was dropped never comes, however long this waits.
    func wait(_ done: () -> Bool) async throws {
      for _ in 0..<500 where !done() { try await Task.sleep(for: .milliseconds(10)) }
    }
    try await wait { seen.start != nil }
    try await Task.sleep(for: .milliseconds(100))
    let start = try #require(seen.start)
    start()
    try await wait { seen.change == 5 && seen.work == 5 }
    #expect(seen.change == 5)
    #expect(seen.work == 5)
  }
}
#endif
