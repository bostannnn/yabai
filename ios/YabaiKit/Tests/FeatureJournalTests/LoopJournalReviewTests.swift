#if os(macOS)
import AppKit
import CoreModel
import SwiftUI
import Testing
import YabaiUI

@testable import FeatureJournal

@MainActor
struct LoopJournalReviewTests {
  @Test func periodBrowsersAndConfirmation() async throws {
    let names = ["Rivers", "The last orchard", "Painted tides", "Glass bridges"]
    let genres = ["History", "Poetry", "Adventure", "Mystery"]
    let books = names.enumerated().map { index, name in
      localBook(name).copy {
        $0.bookMetadata = BookMetadata(authors: ["A. Rivers"], genres: [genres[index], "Fiction"])
        if index == 3 { $0.kind = .COMIC }
      }
    }
    let now = jDate(10, 25)
    let end = jDate(10, 20, 12)
    let events = books.map { jEvent($0.id, item: $0, type: .FINISHED, fromPage: 1, page: 80, at: end) }
    let sessions = books.map { jSession($0.id, item: $0, start: end - 3_900_000, end: end, from: 1, to: 80) }
    let entries = books.prefix(3).enumerated().map { jEntry($1, rating: 10 - $0, at: end) }
    let snapshot = JournalStateComputer(nowEpochMillis: { now }).snapshot(
      events: events, sessions: sessions, entries: entries,
      catalogItemsById: ModelStringMap(books.map { ($0.id, $0) }), timeZone: journalTestZone)
    let state = JournalScreenState(snapshot: snapshot,
      time: JournalCurrentTimeState(timeZone: journalTestZone, clock: { now }))
    let groups = journalMostReadGroups(state.overview.topFacets, state.overview.mediaByItemId())
    let category = try #require(groups.max { $0.rows.count < $1.rows.count })
    #expect(state.overview.browserTitles(reading: state.reading, waitingOnly: nil).count == 3)
    let cases: [(String, JournalSheetPage)] = [
      ("stacks", .stacks), ("readtime", .readingTime), ("taste", .allNames(category)),
    ]
    for (name, page) in cases {
      state.pages = [page]
      try await mount(ScrollView {
        JournalSheetPageContent(page: page, state: state, onSave: { _, _, _ in }, onOpenInLibrary: nil)
      }, name)
    }
    try await mount(JournalHistoryConfirmation(cancel: {}, remove: {
      Issue.record("Unexpected removal")
    }).padding(AppLayout.dialogInset), "resetlog")
    let list = JournalFinishedList(id: "rivers", name: "Rivers and crossings", startedAtEpochMillis: jDate(10, 12),
      finishedAtEpochMillis: end, bookCount: books.count, seriesCount: 2, readMillis: 15_600_000, books: books)
    try await mount(JournalListFinishedDialog(list: list, cover: { item in
      AnyView(JournalCoverArt(item: jEvent(item: item).toItemRef(), catalogItem: item))
    }, now: now, onDeleteList: { Issue.record("Unexpected deletion") }, onDone: {})
      .padding(AppLayout.dialogInset), "listwin")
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
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/review60-journal")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try data.write(to: directory.appendingPathComponent(name + ".png"))
  }
}
#endif
