#if os(macOS)
import AppKit
import CoreModel
import SwiftUI
import Testing
import YabaiUI
import FeatureLibrary
@testable import FeatureLibraryShelves

@MainActor struct LoopLibraryShelvesReviewTests {
  @Test func nextShelfAndLayout() async throws {
    var shelves = browserShelves(["1", "3", "5"])
    shelves.nextInSeries = ["2", "4", "6"].map {
      NextInSeriesShelfItem(item: browserComic($0), currentItem: browserComic(String((Int($0) ?? 2) - 1)), lastActivityAtEpochMillis: 100)
    }
    let browser = try LibraryShelfItemsBrowserState(shelves: shelves, kind: .NextInSeries)
    try await capture(LibraryShelfItemsBrowser(state: browser).modifier(LibraryShelfBrowserTopBar(state: browser)), "next")
    try await capture(AppSheetLayout(title: "Sort and display", height: .content) {
      LibraryBrowseOptionsContent(state: browser.options)
    } primaryAction: { LoopDoneButton(action: browser.options.dismiss) }, "shelfSort")
    browser.selectOption(section: "layout", option: "list")
    #expect(browser.kind == .NextInSeries)
    let zone = LibraryShelvesZoneState(state: .init(recentlyFinished: [
      .init(item: browserComic("7"), progress: shelfProgress(fraction: 1, isFinished: true))
    ]))
    #expect(zone.cardItem == nil)
    try await capture(LibraryShelvesZone(state: zone, coverImageUrlProvider: { _, _ in nil }, onCoverVisible: { _, _ in })
      .padding(AppLayout.gutter), "inactive")
  }

  private func capture(_ view: some View, _ name: String) async throws {
    let size = CGSize(width: 393, height: 852)
    let content = view.frame(width: size.width, height: size.height, alignment: .top)
      .background(DesignTokens.graphite.colors.background.color)
      .appTheme(DesignTokens.graphite).environment(\._accessibilityReduceMotion, true)
    let host = NSHostingView(rootView: content)
    let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    window.orderFront(nil)
    defer { window.orderOut(nil); window.contentView = nil }
    host.layoutSubtreeIfNeeded()
    try await Task.sleep(for: .milliseconds(260))
    host.layoutSubtreeIfNeeded()
    let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: image)
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
      .deletingLastPathComponent().appendingPathComponent(".build/review60-core")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let data = try #require(image.representation(using: .png, properties: [:]))
    try data.write(to: folder.appendingPathComponent(name + ".png"))
  }
}
#endif
