import FeatureReaderCore
import Foundation
import Synchronization
import Testing
@testable import FeatureReaderPDF

@MainActor struct PdfPageThumbnailsTest {
  private let document = URL(fileURLWithPath: "test.pdf")

  @Test func `a plate uses a fallback until the page shape is known and bounds extreme formats`() {
    #expect(pdfThumbnailAspect(width: 0, height: 0) == 0.73)
    #expect(pdfThumbnailAspect(width: 300, height: 400) == 0.75)
    #expect(pdfThumbnailAspect(width: 600, height: 400) == 1.5)
    #expect(pdfThumbnailAspect(width: 1, height: 400) == 0.4)
    #expect(pdfThumbnailAspect(width: 400, height: 1) == 1.9)
  }

  @Test func `reopening the strip reuses pictures and the least recently used page is evicted`() async throws {
    let calls = Mutex<[Int]>([]), previews = PdfPreviewState(maxEntries: 2)
    func load(_ index: Int) async throws -> PdfReadyPage? {
      try await previews.load(document: document, page: index) { _, page, _ in
        calls.withLock { $0.append(page) }
        return .Ready(.init(bitmap: try pdfImage(width: 3, height: 4), pageIndex: page))
      }.ready
    }
    let first = try #require(try await load(0))
    _ = try await load(1)
    #expect(try await load(0)?.bitmap === first.bitmap)
    _ = try await load(2)
    #expect(previews.cache.get(pageIndex: 0)?.bitmap === first.bitmap)
    #expect(previews.cache.get(pageIndex: 1) == nil)
    _ = try await load(1)
    previews.close()
    #expect(previews.cache.get(pageIndex: 1) == nil)
    #expect(try await load(2) == nil)
    #expect(calls.withLock { $0 } == [0, 1, 2, 1])
  }

  @Test func `overlapping strip and picker tiles share a render`() async throws {
    let scope = ReaderTaskScope(), calls = Mutex<[Int]>([])
    let gate = AsyncStream<Void>.makeStream()
    defer { scope.cancel(); gate.continuation.finish() }
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, renderer: { _, page, edge in
      #expect(edge == 420)
      calls.withLock { $0.append(page) }
      for await _ in gate.stream {}
      try Task.checkCancellation()
      return .Ready(.init(bitmap: try pdfImage(width: 300, height: 420), pageIndex: page))
    })
    screen.setDocument(.Ready(document))
    screen.togglePages()
    #expect(!screen.pagesOpen)
    screen.installInfo(.Ready(pageCount: 100))
    screen.navigateToPage(76)
    let strip = PdfPreviewItemState(), picker = PdfPreviewItemState()
    let first = Task.immediate { try await strip.load(screen: screen, index: 76) }
    try await pdfEventually { calls.withLock { !$0.isEmpty } }
    screen.togglePages()
    #expect(screen.pagesOpen && screen.selectedPages == [76])
    #expect(screen.position.footer == "Page 77 of 100 · 77%")
    let second = Task.immediate { try await picker.load(screen: screen, index: 76) }
    gate.continuation.finish()
    try await first.value
    try await second.value
    let image = try #require(strip.result.ready?.bitmap)
    #expect(picker.result.ready?.bitmap === image)
    #expect(picker.shouldFade)
    screen.dismissPages()
    strip.clear()
    try await strip.load(screen: screen, index: 76)
    #expect(strip.result.ready?.bitmap === image && !strip.shouldFade)
    #expect(calls.withLock { $0 } == [76])
  }

  @Test func `leaving a tile cancels queued work and closing discards late results`() async throws {
    let calls = Mutex<[Int]>([]), previews = PdfPreviewState(maxEntries: 4)
    let gate = AsyncStream<Void>.makeStream()
    defer { gate.continuation.finish() }
    let tiles = (0..<3).map { index in
      Task.immediate {
        try await previews.load(document: document, page: index) { _, page, _ in
          calls.withLock { $0.append(page) }
          for await _ in gate.stream {}
          return .Ready(.init(bitmap: try pdfImage(width: 3, height: 4), pageIndex: page))
        }
      }
    }
    try await pdfEventually { calls.withLock { $0.count >= 2 } }
    #expect(calls.withLock { $0.sorted() } == [0, 1])
    tiles[2].cancel()
    await #expect(throws: CancellationError.self) { try await tiles[2].value }
    previews.close()
    gate.continuation.finish()
    #expect(try await tiles[0].value == .Empty)
    #expect(try await tiles[1].value == .Empty)
    #expect(previews.cache.count == 0)
    #expect(calls.withLock { $0.sorted() } == [0, 1])
  }

  @Test func onlyTheLastDepartingTileCancelsASharedDraw() async throws {
    let previews = PdfPreviewState(), started = Mutex(0), cancelled = Mutex(0)
    let render: PdfPageRenderer = { _, _, _ in
      started.withLock { $0 += 1 }
      do { try await Task.sleep(for: .seconds(10)) }
      catch { cancelled.withLock { $0 += 1 }; throw error }
      return .Empty
    }
    let strip = Task.immediate { try await previews.load(document: document, page: 1, renderer: render) }
    let picker = Task.immediate { try await previews.load(document: document, page: 1, renderer: render) }
    defer { previews.close() }
    try await pdfEventually { started.withLock { $0 > 0 } }
    strip.cancel()
    await #expect(throws: CancellationError.self) { try await strip.value }
    #expect(cancelled.withLock { $0 } == 0)
    picker.cancel()
    await #expect(throws: CancellationError.self) { try await picker.value }
    try await pdfEventually { cancelled.withLock { $0 == 1 } }
    #expect(started.withLock { $0 } == 1)
  }
}

#if os(macOS)
import AppKit
import SwiftUI

extension PdfPageThumbnailsTest {
  @Test func mountedPickerOpensAtTheRestoredPageAndReusesItsStripPicture() async throws {
    let scope = ReaderTaskScope(), calls = Mutex<[Int]>([])
    let image = try pdfImage(width: 300, height: 420)
    let store = PdfStore(saved: .init(itemId: pdfItem().id, locatorType: .PAGE, page: 151))
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store, renderer: { _, page, _ in
      calls.withLock { $0.append(page) }
      return .Ready(.init(bitmap: image, pageIndex: page))
    })
    defer { screen.dispose(); scope.cancel() }
    screen.setDocument(.Ready(document))
    screen.installInfo(.Ready(pageCount: 300))
    let strip = PdfPreviewItemState()
    try await strip.load(screen: screen, index: screen.safePageIndex)
    strip.clear()
    screen.togglePages()
    let size = CGSize(width: 392, height: 852)
    let chrome = PdfReaderChrome(screen: screen, window: size, safeArea: .init())
    let host = NSHostingView(rootView: chrome.frame(width: size.width, height: size.height))
    let window = NSWindow(contentRect: CGRect(origin: .zero, size: size),
                          styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    window.orderFront(nil)
    defer { window.orderOut(nil); window.contentView = nil }
    try await pdfEventually {
      host.layoutSubtreeIfNeeded()
      return screen.previews.cache.get(pageIndex: 150) != nil && screen.previews.cache.get(pageIndex: 152) != nil
    }
    #expect(calls.withLock { $0.filter { $0 == 151 }.count } == 1)
    #expect(screen.previews.cache.get(pageIndex: 151)?.bitmap === image)
    #expect(calls.withLock { $0.count } < 64)
    #expect(store.writes.withLock { $0.isEmpty })
  }
}
#endif
