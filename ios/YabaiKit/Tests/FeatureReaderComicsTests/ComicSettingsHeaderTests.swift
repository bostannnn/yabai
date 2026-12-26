#if os(macOS)
import AppKit
import CoreCommon
import FeatureReaderCore
import SwiftUI
import Testing
@testable import YabaiUI
@testable import FeatureReaderComics

@MainActor struct ComicSettingsHeaderTests {
  @Test func readingSettingsStaysAboveScrollingChoices() throws {
    // Three rows per tab. Use a short panel to force scrolling while the header remains fixed.
    let panelHeight: CGFloat = 216
    let handle: CGFloat = 13
    let slot = ReaderPanelSlot(sheetMaxHeight: panelHeight, windowHeight: 667)
    var dismissed = false
    let sheet = ComicsReaderPreferencesSheet(reader: ComicsReaderState(initialPage: 0, pageCount: 3),
      pageNumbersVisible: true, isOpen: true, slot: slot, onDismiss: { dismissed = true },
      onPageNumbersVisibleChanged: { _ in })
    var tree = ""
    dump(sheet.body, to: &tree, maxDepth: 18, maxItems: 500)
    #expect(tree.contains("comics-preferences-sheet-close"))

    // The gradient starts above the header, behind the handle. Composite it
    // at the full sheet height before clipping the reference to the header.
    let depth = LoopSurfaceDepth(colors: EnvironmentValues().loopColors, oled: false, increasedContrast: false, readerPhone: true)
    let content = sheet.environment(\.readerGlassEnabled, false)
      .overlay(alignment: .top) {
        AppPanelHeader("Reading settings", actions: { ReaderSettingsDone(action: {}) }).environment(\.loopSheet, true)
          .foregroundStyle(EnvironmentValues().loopColors.onBackground)
          .background(alignment: .top) {
            LoopPanelFill()
              .clipShape(RoundedRectangle(cornerRadius: AppSheetMetrics.radius, style: .circular))
              .shadow(color: depth.shadow, radius: depth.radius, y: depth.offset)
              .frame(height: panelHeight).offset(y: -handle)
          }
          .clipped().allowsHitTesting(false)
      }.frame(width: 375, height: 667).appTheme(DesignTokens.graphite)
    let host = NSHostingView(rootView: content)
    let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 375, height: 667),
                          styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    window.orderFront(nil)
    defer { window.orderOut(nil); window.contentView = nil }
    host.layoutSubtreeIfNeeded()
    func scrollView(_ view: NSView) -> NSScrollView? {
      if let scroll = view as? NSScrollView, let rows = scroll.documentView,
         rows.bounds.height > scroll.documentVisibleRect.height { return scroll }
      return view.subviews.lazy.compactMap { scrollView($0) }.first
    }
    let scroll = try #require(scrollView(host))
    let rows = try #require(scroll.documentView)
    let top: CGFloat = 667 - panelHeight + handle
    let header = CGRect(x: 12, y: top, width: 351, height: 64)
    #expect(scroll.convert(scroll.bounds, to: host).minY > header.maxY)
    func pixels(_ rect: CGRect) throws -> Data {
      let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: rect))
      host.cacheDisplay(in: rect, to: bitmap)
      return Data(bytes: try #require(bitmap.bitmapData), count: bitmap.bytesPerRow * bitmap.pixelsHigh)
    }
    let expected = try pixels(header.offsetBy(dx: 0, dy: -top))
    func checkHeader() throws {
        let actual = try pixels(header)
        #expect(actual.count == expected.count)
        #expect(zip(actual, expected).allSatisfy { abs(Int($0) - Int($1)) <= 1 })
    }
    try checkHeader()
    let before = scroll.documentVisibleRect
    rows.scroll(CGPoint(x: 0, y: rows.bounds.maxY - before.height))
    scroll.reflectScrolledClipView(scroll.contentView)
    host.layoutSubtreeIfNeeded()
    #expect(scroll.documentVisibleRect.minY > before.minY + header.height)
    try checkHeader()
    #expect(!dismissed)
    let close = host.convert(CGPoint(x: 347, y: top + 36), to: nil)
    for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
      window.sendEvent(try #require(NSEvent.mouseEvent(with: type, location: close, modifierFlags: [],
        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
        context: nil, eventNumber: 0, clickCount: 1, pressure: 1)))
    }
    #expect(dismissed)
  }

  @Test func comicPreferencesRender() throws {
    let size = CGSize(width: 393, height: 640)
    let sheet = ComicsReaderPreferencesSheet(reader: ComicsReaderState(initialPage: 0, pageCount: 3),
      pageNumbersVisible: true, isOpen: true, slot: .init(sheetMaxHeight: 448, windowHeight: size.height),
      onDismiss: {}, onPageNumbersVisibleChanged: { _ in })
    let host = NSHostingView(rootView: sheet.environment(\.readerGlassEnabled, false)
      .frame(width: size.width, height: size.height)
      .appTheme(DesignTokens.graphite).background(DesignTokens.graphite.colors.background.color))
    let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless,
                          backing: .buffered, defer: false)
    window.contentView = host
    defer { window.orderOut(nil); window.contentView = nil }
    window.orderFront(nil)
    host.layoutSubtreeIfNeeded()
    #expect(host.bounds.size == size)
    let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: bitmap)
    let image = try #require(bitmap.representation(using: .png, properties: [:]))
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
      .deletingLastPathComponent().appendingPathComponent(".build/loop-reader-renders")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try image.write(to: folder.appendingPathComponent("comicprefs.png"))
  }

  @Test func pagesPanelIdentifiers() throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let screen = ComicsReaderScreenState(item: screenItem(), pageSource: try ScreensPageSource(),
      progressStore: ScreensProgress(), preferencesStore: ScreensPreferences(), scope: scope, onBack: {})
    screen.panel = .pages
    let pages = ComicPagesPanel(screen: screen, position: .init(spreadIndex: 0, indexes: [0], pageCount: 3),
      slot: .init(sheetMaxHeight: 350))
    var tree = ""
    dump(pages.body, to: &tree, maxDepth: 18, maxItems: 500)
    #expect(tree.contains("comic-pages-panel"))
    #expect(tree.contains("comic-pages-current"))
    #expect(tree.contains("Page 1 of 3 · 33%"))
  }
}
#endif
