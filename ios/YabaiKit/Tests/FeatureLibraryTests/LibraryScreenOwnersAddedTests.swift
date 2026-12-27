import CoreGraphics
import CoreModel
import Foundation
import Synchronization
import Testing

@testable import FeatureLibrary

private actor CoverLoaderFake: LibraryCoverImageLoader {
  let image: CGImage
  var outcome = 0
  init(image: CGImage) { self.image = image }
  func setOutcome(_ outcome: Int) { self.outcome = outcome }
  func load(_ request: LibraryCoverImageRequest) async throws -> CGImage? {
    switch outcome {
    case 1: return nil
    case 2: throw CancellationError()
    default: return image
    }
  }
}
@MainActor struct LibraryScreenOwnersAddedTests {
  @Test
  func added_cover_loader_preserves_previous_success_resets_identity_and_propagates_cancellation()
    async throws
  {
    let colorSpace = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    let context = try #require(
      CGContext(
        data: nil, width: 30, height: 20, bitsPerComponent: 8, bytesPerRow: 120, space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    let image = try #require(context.makeImage())
    let loader = CoverLoaderFake(image: image)
    let state = LibraryCoverImageState()
    let request = LibraryCoverImageRequest(imageURL: "cover-v0", variant: .Grid, density: 3)
    #expect(request.size == libraryCoverImageRequestSize(.Grid, density: 3))
    #expect(request.decodePolicy == libraryCoverImageDecodePolicy(.Grid))
    try await state.load(identity: "book", request: request, loader: loader)
    #expect(state.image === image)
    #expect(state.aspect == 1)  // The printed ratio is clamped, as Kotlin.
    await loader.setOutcome(1)
    try await state.load(
      identity: "book", request: .init(imageURL: "cover-v1", variant: .Grid), loader: loader)
    #expect(state.image === image)
    // Its address is looked up again after a sync. The picture stays meanwhile.
    try await state.load(identity: "book", request: nil, loader: loader)
    #expect(state.image === image)
    // The server has another picture for it, and its file isn't here yet.
    await loader.setOutcome(0)
    try await state.load(identity: "book", artwork: "server/1", request: request, loader: loader)
    try await state.load(identity: "book", artwork: "server/1", request: nil, loader: loader)
    #expect(state.image === image)
    try await state.load(identity: "book", artwork: "server/2", request: nil, loader: loader)
    #expect(state.image == nil)
    await loader.setOutcome(1)
    try await state.load(identity: "another", request: request, loader: loader)
    #expect(state.image == nil)
    await loader.setOutcome(2)
    await #expect(throws: CancellationError.self) {
      try await state.load(identity: "another", request: request, loader: loader)
    }
  }
  @Test func added_restore_reports_scroll_once_and_drag_cancels_pending_restore() async throws {
    var input = LibraryScreenInput(
      source: .KAVITA, browseContextKey: "context", items: (0..<30).map { screenItem(String($0)) })
    input.initialScrollPosition = .init(index: 12, offset: 9)
    var callbacks = LibraryScreenCallbacks()
    var positions: [LibraryScrollPosition] = []
    var scrolled: [Bool] = []
    callbacks.onScrollPositionChanged = { positions.append($0) }
    callbacks.onScrolledChanged = { scrolled.append($0) }
    let state = LibraryScreenState(input: input, callbacks: callbacks)
    state.reportViewport(position: .init(), visible: [0], scrolling: false)
    #expect(positions.isEmpty)
    try await state.restoreIfReady()
    #expect(state.scrollCommand?.position == input.initialScrollPosition)
    state.reportViewport(position: input.initialScrollPosition, visible: [12], scrolling: true)
    state.reportViewport(position: input.initialScrollPosition, visible: [12], scrolling: true)
    #expect(positions == [input.initialScrollPosition])
    #expect(scrolled == [false, true])
    #expect(state.scrollingForward)
    input.browseContextKey = "another"
    input.initialScrollPosition = .init(index: 24, offset: 6)
    state.update(input)
    #expect(state.pendingScrollRestore != nil)
    state.reportViewport(position: .init(index: 2), visible: [2], scrolling: true)
    #expect(state.pendingScrollRestore == nil)
    state.backToTop()
    #expect(state.scrollCommand?.position == .init())
  }
  @Test func added_badge_owner_emits_prefix_then_window_and_clears_when_unneeded() async throws {
    let state = LibraryWindowBadgesState()
    let sizes = Mutex<[Int]>([])
    let items = (0..<40).map { screenItem(String($0)) }
    try await state.resolve(items: items, needed: true) { items in
      sizes.withLock { $0.append(items.count) }
      return .init(locallyAvailableItemIds: ModelStringSet(items.map(\.id)))
    }
    #expect(sizes.withLock { $0 } == [30, 40])
    #expect(state.value.locallyAvailableItemIds.count == 40)
    try await state.resolve(items: items, needed: false) { _ in
      Issue.record("Unneeded badges must not resolve")
      return .init()
    }
    #expect(state.value.locallyAvailableItemIds.isEmpty)
  }
  @Test func added_line55_saved_sheet_state_and_requests() throws {
    var input = LibraryScreenInput(source: .LOCAL, browseContextKey: "filters")
    input.filterPanelRequest = 1
    let state = LibraryScreenState(input: input)
    #expect(state.saved.isFilterSheetOpen)
    state.dismissFilters()
    input.filterPanelRequest = 2
    state.update(input)
    #expect(state.saved.isFilterSheetOpen)
    let saved = try JSONDecoder().decode(
      LibraryScreenSavedState.self, from: JSONEncoder().encode(state.saved))
    #expect(LibraryScreenState(input: input, saved: saved).saved == saved)
  }
}
