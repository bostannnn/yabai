#if os(macOS)
import AppKit
import CoreModel
import FeatureDownloads
import FeatureLibrary
import FeatureNavigation
import SwiftUI
import Testing
import YabaiUI

@testable import YabaiApp

@MainActor
struct LoopConnectivityReviewTests {
  @Test func cachedLibraryAndRetry() async throws {
    let books = ["Rivers", "The last orchard", "Painted tides", "Glass bridges", "Lanterns"].map { name in
      ReadableItem(id: name, sourceType: .GRIMMORY, libraryId: "library", title: name, format: .EPUB,
        bookMetadata: BookMetadata(author: "A. Rivers"))
    }
    let progress = ItemProgressSummary(label: "Resume", fraction: 0.4, currentPage: 120, pageCount: 300)
    let actions = LibraryItemActionContext(
      progressByItemId: ModelStringMap(books.prefix(3).map { ($0.id, progress) }),
      locallyAvailableItemIds: [books[1].id])
    var slots = LibraryScreenSlots()
    var retries = 0
    var checking = Data()
    for offline in [false, true] {
      var input = LibraryScreenInput(source: .GRIMMORY, browseContextKey: "cached", items: books)
      let page = LibraryFoldPage()
      page.update(items: Array(books.prefix(3)), progressByItemId: actions.progressByItemId)
      input.foldPage = page
      #expect(page.books.count == 3)
      input.actionContext = actions
      // Match LibraryScreenBinding. The empty state and the grid read different inputs.
      input.actionContext.sourceUnreachable = offline
      input.sourceUnreachable = input.actionContext.sourceUnreachable
      input.totalItemCount = books.count
      input.gridCellSizeDp = 140
      let state = LibraryScreenState(input: input, callbacks: .init())
      #expect(state.effectiveContext.isOutOfReach(item: books[0]) == offline)
      #expect(!state.effectiveContext.isOutOfReach(item: books[1]))
      let retry: (() -> Void)? = offline ? { retries += 1 } : nil
      let badge = LibraryConnectionBadge(name: SourceType.GRIMMORY.displayName(), retry: retry)
      #expect(badge.word == (offline ? "Offline" : "Checking"))
      #expect(badge.announcement == (offline
        ? "Grimmory connection is offline. Downloaded and cached content only. Retry connection."
        : "Grimmory connection is checking"))
      slots.foldTools = { screen, pane in
        AnyView(LibraryFoldTools(state: screen, pane: pane,
          downloads: AnyView(DownloadsButton(state: .init(), open: {}))) {
            LibrarySourceHeading(badge: badge, menu:
              SourceNavigationMenu(sourceOrder: [.GRIMMORY, .LOCAL], currentSource: .GRIMMORY) { _ in }, screen: screen)
          })
      }
      let image = try await mount(LibraryScreen(state: state, slots: slots), offline ? "offline" : "checking")
      if offline { #expect(!checking.elementsEqual(image)) }
      else { checking = image }
      #expect(state.input.items == books)
      #expect(state.input.actionContext.locallyAvailableItemIds.contains(books[1].id))
      badge.retry?()
    }
    #expect(retries == 1)
  }

  private func mount<V: View>(_ view: V, _ name: String) async throws -> Data {
    let frame = CGRect(x: 0, y: 0, width: 393, height: 852)
    let content = view.frame(width: frame.width, height: frame.height)
      .background(DesignTokens.graphite.colors.background.color)
      .appTheme(DesignTokens.graphite).environment(\._accessibilityReduceMotion, true)
    let host = NSHostingView(rootView: content)
    let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    window.orderFront(nil)
    defer { window.orderOut(nil); window.contentView = nil }
    host.layoutSubtreeIfNeeded()
    try await Task.sleep(for: .milliseconds(300))
    host.layoutSubtreeIfNeeded()
    let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: image)
    let data = try #require(image.representation(using: .png, properties: [:]))
    #expect(image.pixelsWide >= 393 && image.pixelsHigh >= 852)
    let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/review60-journal")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try data.write(to: directory.appendingPathComponent(name + ".png"))
    return data
  }
}
#endif
