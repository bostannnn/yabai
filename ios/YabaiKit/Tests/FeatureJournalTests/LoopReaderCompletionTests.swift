#if os(macOS)
import AppKit
import CoreModel
import SwiftUI
import Testing
import YabaiUI

@testable import FeatureJournal

@MainActor
@Suite(.serialized) struct LoopReaderCompletionTests {
  @Test func finishedReader() async throws {
    let books = ["The North Shore", "Night Crossing", "Lake Atlas", "Rock Pools"].map { localBook($0) }
    let colors = appCoverColors(
      .init(ambient: Int32(bitPattern: 0xff443322), ambientSecond: Int32(bitPattern: 0xff665544), accent: nil),
      dark: true, fallbackAccent: DesignTokens.graphite.colors.primary,
      fallbackOnAccent: DesignTokens.graphite.colors.onPrimary)
    for fromList in [false, true] {
      let label = fromList ? "Up next in Coastal walks" : "Up next in Shorelines"
      let next = JournalFinishedNext(item: books[1], title: books[1].title, label: label)
      let state = JournalFinishedState(next: next, fromList: fromList, onSave: { _, _ in }, onClose: { _ in })
      try await state.appear(reduceMotion: true)
      try await state.rating.appear(animate: true, reduceMotion: true)
      #expect(state.backLabel == (fromList ? "Back to the list" : "Back to library"))
      try await mount(AppCoverAccentTheme(colors: colors) {
        VStack(spacing: .zero) {
          AppPanelHeader(nil, onClose: {}, contentColor: colors.content.color)
          JournalFinishedScreen(item: books[0], title: books[0].title, subtitle: "Alex Quinn",
                                colors: colors, state: state, sleep: { _ in })
        }.background(colors.tintStart.color)
      }, fromList ? "orderend" : "end")
    }
    let now = jDate(10, 25)
    let list = JournalFinishedList(id: "shore", name: "Coastal walks", startedAtEpochMillis: jDate(10, 18),
                                  finishedAtEpochMillis: now, bookCount: books.count, seriesCount: 1,
                                  readMillis: 13_500_000, books: books)
    try await mount(JournalListFinishedDialog(list: list, cover: { item in
      AnyView(JournalCoverArt(item: jEvent(item: item).toItemRef(), catalogItem: item))
    }, now: now, onDeleteList: { Issue.record("Unexpected deletion") }, onDone: {})
      .padding(AppLayout.dialogInset), "listend")
  }

  private func mount<V: View>(_ view: V, _ name: String) async throws {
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
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/review60-readers")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try data.write(to: directory.appendingPathComponent(name + ".png"))
  }
}
#endif
