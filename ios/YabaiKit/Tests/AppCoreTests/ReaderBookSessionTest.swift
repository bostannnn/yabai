#if os(macOS)
import AppKit
import CoreCommon
import CoreModel
import FeatureReaderCore
import SwiftUI
import Testing
import YabaiUI

@MainActor struct ReaderBookSessionTest {
  @Test func replacingABookInOneSlotDisposesItWithItsOwnLatestCallbacks() async throws {
    let h = try ReaderPersistenceHarness()
    defer { h.scope.cancel() }
    try await h.store.hydrate()
    let visits = HostedVisits(store: h.store, scope: h.scope)
    let books = [FormatType.CBZ, .CBZ, .EPUB, .EPUB].enumerated().map { index, format in
      persistenceItem("local:\(index)", source: .LOCAL, format: format).copy {
        $0.title = "Book \(index)"
        $0.pageCount = index + 10
      }
    }
    func scene(_ book: ReadableItem) -> some View {
      ReaderHost(item: book, factories: [VisitFactory(visits: visits)], onBack: {})
        .frame(width: 393, height: 852).appTheme(DesignTokens.graphite)
    }
    let first = try #require(books.first)
    let host = NSHostingView(rootView: scene(first.copy { $0.title = "Before refresh" }))
    let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 393, height: 852),
                          styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    defer { window.orderOut(nil); window.contentView = nil }
    window.orderFront(nil)
    host.layoutSubtreeIfNeeded()
    try await pendingUntil { visits.current?.title == "Before refresh" }
    for (index, book) in books.enumerated() {
      visits.now.set(Int64(index * 100))
      host.rootView = scene(book)
      host.layoutSubtreeIfNeeded()
      try await pendingUntil { visits.current?.title == book.title && visits.saved.count == index }
      #expect(visits.saved == books.prefix(index).map(\.title))
    }
    try await h.drain()
    let sessions = visits.recorder.inputs.withLock { $0 }.sorted { $0.startedAtEpochMillis < $1.startedAtEpochMillis }
    #expect(sessions.map(\.item.id) == books.dropLast().map(\.id))
    for (index, book) in books.dropLast().enumerated() {
      #expect(h.store.getProgress(item: book)?.page == index + 2)
      #expect(h.store.getSession(item: book)?.preferences["setting"] == book.title)
      let session = try #require(sessions.first { $0.item.id == book.id })
      #expect(session.fromPage == 1 && session.toPage == index + 3)
      #expect(session.startedAtEpochMillis == Int64(index * 100))
      #expect(session.endedAtEpochMillis == Int64(index + 1) * 100)
    }
    let last = try #require(books.last)
    #expect(h.store.getProgress(item: last) == nil)
  }
}

@MainActor private final class HostedVisits {
  let store: any ReaderSessionStore
  let scope: TaskScope
  let recorder = RecordingReadingSessions()
  let now = CurrentValueFlow<Int64>(0)
  var current: ReadableItem?
  var saved: [String] = []

  init(store: any ReaderSessionStore, scope: TaskScope) {
    self.store = store
    self.scope = scope
  }
}

private struct VisitFactory: ReaderScreenFactory {
  let visits: HostedVisits
  let chrome = ReaderChrome.Immersive
  func supports(item: ReadableItem) -> Bool { true }
  func content(item: ReadableItem, onBack: @escaping @MainActor () -> Void,
               navigationActions: ReaderNavigationActions) -> some View {
    VisitProbe(item: item, visits: visits)
  }
}

// Like the Compose test, all formats share the same factory and the same view type.
private struct VisitProbe: View {
  let item: ReadableItem
  let visits: HostedVisits
  @State private var lifecycle: ReaderSessionLifecycle

  init(item: ReadableItem, visits: HostedVisits) {
    self.item = item
    self.visits = visits
    let tracker = ReaderActiveSessionTracker(item: item, recorder: visits.recorder, scope: visits.scope,
                                              nowEpochMillis: { [now = visits.now] in now.value })
    _lifecycle = State(initialValue: ReaderSessionLifecycle(onStart: {
      tracker.start(page: 1, percent: nil)
    }, onLeave: { reason in
      guard reason == .Dispose else { return }
      let page = (item.pageCount ?? 10) - 8
      tracker.flushAndReset(page: page + 1, percent: nil, pageCount: item.pageCount)
      visits.store.saveProgress(item: item, locator: .init(locatorType: .PAGE, page: page))
    }, onBack: {}))
  }

  var body: some View {
    ReaderSessionLifecycleEffect(lifecycle: lifecycle) {
      Text(item.title)
        .onChange(of: item, initial: true) { _, latest in visits.current = latest }
        .onDisappear {
          visits.store.updateSession(item: item, preferences: ["setting": item.title])
          visits.saved.append(item.title)
        }
    }
  }
}
#endif
