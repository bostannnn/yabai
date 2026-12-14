#if os(macOS)
import AppKit
import CoreModel
import Observation
import SwiftUI
import Testing
@testable import FeatureLibrary

@MainActor @Observable private final class MarqueeVisibility: LibraryTimelineObserver {
  var enabled = true
  @ObservationIgnored var changes: [Bool] = []
  func timelineChanged(_ running: Bool) { changes.append(running) }
}

private struct MountedShelfCard: View {
  let visibility: MarqueeVisibility
  // A narrow but overflowing title keeps the real one-pass wait short.
  let title = String(repeating: "i", count: 32)

  var body: some View {
    ScrollView {
      ScrollView(.horizontal) {
        LibraryCoverActionCard(
          item: screenItem("marquee", title: title, source: .LOCAL), title: title,
          coverImageUrlProvider: { _, _ in nil }, onClick: {})
          .frame(width: 64)
      }
    }
    .environment(\.scenePhase, .active)
    .environment(\.libraryMarqueesEnabled, visibility.enabled)
    .environment(\.libraryTimelineObserver, visibility)
  }
}

@MainActor struct LibraryMountedReselectionTests {
  @Test func mountedCardStopsWhileCoveredDelaysAgainAndSettles() async throws {
    let visibility = MarqueeVisibility()
    let mount = ScreenTestMount(
      MountedShelfCard(visibility: visibility).environment(\._accessibilityReduceMotion, false))
    defer { mount.close() }
    try await mount.settle { visibility.changes == [true] }
    visibility.enabled = false
    try await mount.settle { visibility.changes == [true, false] }
    visibility.enabled = true
    mount.host.layoutSubtreeIfNeeded()
    try await Task.sleep(for: .milliseconds(500))
    #expect(visibility.changes == [true, false])
    try await mount.settle { visibility.changes == [true, false, true] }
    let deadline = ContinuousClock.now + .seconds(8)
    while visibility.changes.count == 3 && ContinuousClock.now < deadline {
      try await Task.sleep(for: .milliseconds(50))
    }
    #expect(visibility.changes == [true, false, true, false])
    try await Task.sleep(for: .milliseconds(1500))
    #expect(visibility.changes == [true, false, true, false])
  }

  @Test func reduceMotionKeepsLongTitlesStationary() async throws {
    let visibility = MarqueeVisibility()
    let mount = ScreenTestMount(
      MountedShelfCard(visibility: visibility).environment(\._accessibilityReduceMotion, true))
    defer { mount.close() }
    try await Task.sleep(for: .seconds(LibraryCardMarqueeState.delay + 0.5))
    #expect(visibility.changes.isEmpty)
  }

  @Test func reselectBringsMountedTopSlotBackToItsInitialPosition() async throws {
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "reselect",
      items: (1...120).map { screenItem(String($0)) })
    input.hasTopContent = true
    let screen = LibraryScreenState(input: input)
    var slots = LibraryScreenSlots()
    slots.topContent = { _ in AnyView(Color.clear.frame(height: 400)) }
    let mount = ScreenTestMount(LibraryScreen(state: screen, slots: slots))
    defer { mount.close() }
    func findScroll(_ view: NSView) -> NSScrollView? {
      if let scroll = view as? NSScrollView { return scroll }
      for child in view.subviews {
        if let scroll = findScroll(child) { return scroll }
      }
      return nil
    }
    try await mount.settle { screen.visibleIndices.contains(0) }
    let scroll = try #require(findScroll(mount.host))
    let clip = scroll.contentView
    let initial = clip.bounds.minY
    clip.scroll(to: .init(x: 0, y: initial + 1800))
    scroll.reflectScrolledClipView(clip)
    try await mount.settle { !screen.visibleIndices.contains(0) && screen.scrolled }
    try #require(clip.bounds.minY > initial + 1000)
    screen.requestScrollToTop()
    try await mount.settle { abs(clip.bounds.minY - initial) <= 1 }
    #expect(abs(clip.bounds.minY - initial) <= 1)
    try await mount.settle { screen.visibleIndices.contains(0) }
    #expect(screen.scrollPosition == .init())
  }

  @Test func reselectSupersedesAnUnloadedRestore() async throws {
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "restore")
    input.initialScrollPosition = .init(index: 95, offset: 37)
    let screen = LibraryScreenState(input: input)
    #expect(screen.pendingScrollRestore != nil)
    screen.requestScrollToTop()
    let command = try #require(screen.scrollCommand)
    #expect(!command.animated && command.position == .init() && screen.pendingScrollRestore == nil)
    try await screen.restoreIfReady()
    #expect(screen.scrollCommand == command)
  }
}
#endif
