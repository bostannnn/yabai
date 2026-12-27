import CoreModel
import Observation
import SwiftUI
import Synchronization
import Testing
@testable import FeatureLibrary

@MainActor struct LibraryViewportTests {
  @Test func glassDockTracksDeliberateDragsAndRestoresAtTop() {
    var travel = LibraryDockTravel()
    func next(offset: CGFloat, hidden: Bool) -> Bool {
      travel.update(offset: offset, hidden: hidden)
    }
    #expect(!next(offset: 200, hidden: false))
    travel.begin(at: 200)
    #expect(!next(offset: 223, hidden: false))
    #expect(next(offset: 224, hidden: false))
    #expect(next(offset: 217, hidden: true))
    #expect(!next(offset: 216, hidden: true))
    travel.begin(at: nil)
    #expect(next(offset: 90, hidden: true))
    #expect(!next(offset: -2, hidden: true))
  }

  @Test func chromeObservesOnlyThresholdsAndLetters() {
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "letters", items: [
      screenItem("a", title: "Alice"), screenItem("b", title: "Anne"), screenItem("c", title: "Batman"),
    ])
    input.sortMode = .TITLE
    let screen = LibraryScreenState(input: input)
    screen.setGridColumns(3)
    screen.reportViewport(position: .init(index: 1, offset: 1), visible: [1, 2], scrolling: true)
    #expect(screen.backToTopVisible && screen.activeLetter == "A")
    let letter = Mutex(false)
    let button = Mutex(false)
    withObservationTracking { _ = screen.activeLetter } onChange: { letter.withLock { $0 = true } }
    withObservationTracking { _ = screen.backToTopVisible } onChange: { button.withLock { $0 = true } }
    screen.reportViewport(position: .init(index: 2, offset: 20), visible: [2, 3], scrolling: true)
    #expect(!letter.withLock { $0 } && !button.withLock { $0 })
    screen.reportViewport(position: .init(index: 3, offset: 20), visible: [3], scrolling: true)
    #expect(letter.withLock { $0 } && !button.withLock { $0 })
    screen.reportViewport(position: .init(index: 3), visible: [3], scrolling: false)
    #expect(button.withLock { $0 } && !screen.backToTopVisible)
    screen.setGridColumns(1)
    #expect(screen.backToTopVisible)
  }

  @Test func flingDelaysKeyResolutionAndUsesLatestDirection() async throws {
    let books = (1...8).map { screenItem(String($0)) }
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "fling", items: books)
    input.gridCellSizeDp = 120
    let state = LibraryScreenState(input: input)
    let keys = Mutex<[String]>([])
    var signaled: [String] = []
    state.prefetchKey = { item, _ in
      keys.withLock { $0.append(item.id) }
      return item.id
    }
    state.onCoverVisible = { item, _ in signaled.append(item.id) }
    state.reportViewport(position: .init(index: 1), visible: [1, 2], scrolling: true)
    let task = Task { try await state.observePrefetch(generation: 0) }
    defer { task.cancel() }
    for i in [3, 4, 5, 2] {
      try await Task.sleep(for: .milliseconds(5))
      state.reportViewport(position: .init(index: i), visible: Array(i...i+3), scrolling: true)
    }
    #expect(keys.withLock { $0.isEmpty })
    for _ in 0..<200 where signaled.count < 2 { try await Task.sleep(for: .milliseconds(10)) }
    #expect(keys.withLock { $0 } == books[1...4].map(\.id))
    #expect(signaled == books[1...2].map(\.id))
    task.cancel()
    _ = await task.result
  }
}

#if os(macOS)
import AppKit
import YabaiUI

@MainActor private final class StripProbe: LibraryTimelineObserver {
  var evaluations = 0
  /// Called once, in the main-actor turn that starts the pass.
  var passStarted: (@MainActor () -> Void)?
  func timelineChanged(_ running: Bool) {
    guard running, let started = passStarted else { return }
    passStarted = nil
    started()
  }
  func stripBodyEvaluated() { evaluations += 1 }
}

extension LibraryViewportTests {
  @Test func closingDuringReversalSavesTheSamePositionAsStayingMounted() async throws {
    let control = try await reverseScroll(closeImmediately: false)
    let departing = try await reverseScroll(closeImmediately: true)
    #expect(departing == control)
  }

  private func reverseScroll(closeImmediately: Bool) async throws -> LibraryScrollPosition {
    let input = LibraryScreenInput(
      source: .KAVITA, browseContextKey: "reversal",
      items: (1...120).map { screenItem(String($0)) })
    let screen = LibraryScreenState(input: input)
    var saves: [LibraryScrollPosition] = []
    screen.callbacks.onScrollPositionChanged = { saves.append($0) }
    let mount = ScreenTestMount(LibraryScreen(state: screen))
    defer { if mount.window.contentView != nil { mount.close() } }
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
    func move(to y: CGFloat) {
      clip.scroll(to: .init(x: 0, y: initial + y))
      scroll.reflectScrolledClipView(clip)
      mount.host.layoutSubtreeIfNeeded()
    }
    for y: CGFloat in [250, 480, 740, 1000, 1300, 1600] {
      let before = saves.last
      move(to: y)
      try await mount.settle { saves.last != before }
      try await Task.sleep(for: .milliseconds(50))
    }
    let bottom = try #require(saves.last)
    saves.removeAll()
    move(to: 1320)
    // Close in this layout turn. Waiting for the reverse scroll callback masks a lost save.
    if closeImmediately { mount.close() }
    try await Task.sleep(for: .milliseconds(350))
    let result = try #require(saves.last)
    #expect(saves == [result])
    if !closeImmediately {
      #expect(result.index > 0 && result.index < bottom.index)
      #expect(result.offset > 0)
    }
    return result
  }

  @Test func queuedViewportCannotFollowAContextOrScreenChange() async throws {
    let tracker = LibraryViewportTracker()
    let mount = ScreenTestMount(
      Color.clear.modifier(LibraryMeasure(index: 0, viewport: tracker))
        .coordinateSpace(name: "library-content"))
    defer { if mount.window.contentView != nil { mount.close() } }
    let screen = LibraryScreenState(input: .init(source: .KAVITA, browseContextKey: "first"))
    var saves: [LibraryScrollPosition] = []
    screen.callbacks.onScrollPositionChanged = { saves.append($0) }
    tracker.geometry = .init(id: screen.viewportID, offset: 0, height: 100)
    tracker.attach(screen, inset: 0, scale: 2)
    try await mount.settle { !saves.isEmpty }
    saves.removeAll()

    func drain() async {
      await withCheckedContinuation { continuation in
        DispatchQueue.main.async { continuation.resume() }
      }
    }
    tracker.geometry = .init(id: screen.viewportID, offset: 100, height: 100)
    tracker.schedule(screen, inset: 0, scale: 2)
    screen.update(.init(source: .KAVITA, browseContextKey: "second"))
    await drain()
    #expect(saves.isEmpty)

    tracker.attach(screen, inset: 0, scale: 2)
    await drain()
    #expect(saves.isEmpty)
    tracker.geometry = .init(id: screen.viewportID, offset: AppLayout.contentTop + 150, height: 100)
    tracker.schedule(screen, inset: 0, scale: 2)
    mount.close() // Exercise the child's disappearance before the tracker's detach.
    tracker.detach(screen)
    let final = try #require(saves.last)
    #expect(final == .init(index: 0, offset: 300))
    let replacement = LibraryScreenState(input: screen.input)
    replacement.callbacks.onScrollPositionChanged = { saves.append($0) }
    tracker.attach(replacement, inset: 0, scale: 2)
    await drain()
    #expect(saves == [final])
    #expect(replacement.visibleIndices.isEmpty)
  }

  /// On a busy phone the last movement and the lifted finger arrive in one turn, before the dock was asked.
  @Test func aPullThatEndsInTheSameTurnStillBringsTheDockBack() async throws {
    let tracker = LibraryViewportTracker()
    let screen = LibraryScreenState(input: .init(source: .KAVITA, browseContextKey: "dock"))
    var hidden = true
    let dock = Binding(get: { hidden }, set: { hidden = $0 })
    func turn() async {
      await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
    }
    func move(to y: CGFloat) {
      tracker.pendingDock = dock
      tracker.geometry = .init(id: screen.viewportID, offset: y, height: 700)
      tracker.schedule(screen, inset: 0, scale: 3)
    }
    tracker.attach(screen, inset: 0, scale: 3)
    move(to: 1000)
    await turn()
    tracker.dragBegan()
    move(to: 935)
    tracker.dragEnded()
    await turn()
    #expect(!hidden)
    // The drag is over: what moves by itself afterwards leaves the dock alone.
    move(to: 1300)
    await turn()
    #expect(!hidden)
  }

  @Test func nativeRestoreAndSecondJumpKeepPixelOffsets() async throws {
    var input = LibraryScreenInput(
      source: .KAVITA, browseContextKey: "restore",
      items: (1...90).map { screenItem(String($0)) })
    input.initialScrollPosition = .init(index: 31, offset: 24)
    let screen = LibraryScreenState(input: input)
    var saved: LibraryScrollPosition?
    screen.callbacks.onScrollPositionChanged = { saved = $0 }
    let mount = ScreenTestMount(LibraryScreen(state: screen))
    defer { mount.close() }
    try await mount.settle { saved == input.initialScrollPosition && screen.visibleIndices.first == 31 }
    let next = LibraryScrollPosition(index: 43, offset: 24)
    screen.requestScroll(next)
    try await mount.settle { saved == next && screen.visibleIndices.first == 43 }
    #expect(screen.visibleIndices == screen.visibleIndices.sorted())
    #expect(screen.visibleIndices.starts(with: [43, 44, 45]))
  }

  @Test func aRowAskedForRestsUnderTheTopBar() async throws {
    var input = LibraryScreenInput(
      source: .KAVITA, browseContextKey: "letters", items: (1...90).map { screenItem(String($0)) })
    input.initialScrollPosition = .init(index: 31)
    let screen = LibraryScreenState(input: input)
    var saved: LibraryScrollPosition?
    screen.callbacks.onScrollPositionChanged = { saved = $0 }
    let mount = ScreenTestMount(LibraryScreen(state: screen, contentTopInset: 100))
    defer { mount.close() }
    // The bar covers the end of the row above, so that row is the first one on screen.
    try await mount.settle { saved?.index == 29 && screen.visibleIndices.contains(31) }
    screen.requestScroll(.init(index: 43))
    try await mount.settle { saved?.index == 41 && screen.visibleIndices.contains(43) }
  }

  @Test func movingStripDoesNotBuildTextOnEveryDisplayUpdate() async throws {
    let probe = StripProbe()
    let book = screenItem("title", title: String(repeating: "A long title ", count: 4))
    let mount = ScreenTestMount(
      LibraryCoverActionCard(item: book, title: book.title, coverImageUrlProvider: { _, _ in nil }, onClick: {})
        .frame(width: 100)
        .environment(\.scenePhase, .active)
        .environment(\._accessibilityReduceMotion, false)
        .environment(\.libraryTimelineObserver, probe))
    defer { mount.close() }
    var evaluations: [Int] = []
    var pictures: [Data] = []
    // The pass lasts about nine seconds of real time, and in the full group one `await` can hand the main actor to
    // other tests for longer than that. So watch it in the turn that starts it: the run loop still draws frames,
    // but no other test runs and the pass cannot end.
    probe.passStarted = {
      @MainActor func frame() {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.025))
        mount.host.layoutSubtreeIfNeeded()
        mount.host.displayIfNeeded()
      }
      @MainActor func picture() { if let pixels = try? mount.pixels() { pictures.append(pixels) } }
      frame()
      picture()
      evaluations.append(probe.evaluations)
      for _ in 0..<12 {
        frame()
        evaluations.append(probe.evaluations)
      }
      picture()
    }
    try await mount.settle { !evaluations.isEmpty }
    let initial = try #require(evaluations.first)
    #expect(initial > 0)
    #expect(evaluations == Array(repeating: initial, count: 13))
    // Without this, a strip that never moved would pass too.
    try #require(pictures.count == 2)
    #expect(pictures[0] != pictures[1])
  }
}
#endif
