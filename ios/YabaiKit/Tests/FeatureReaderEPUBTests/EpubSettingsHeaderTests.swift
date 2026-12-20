#if os(macOS)
import AppKit
import FeatureReaderCore
import SwiftUI
import Testing
@testable import YabaiUI
@testable import FeatureReaderEPUB

@MainActor struct EpubSettingsHeaderTests {
    @Test func readingSettingsStaysAboveScrollingTextTab() throws {
        let harness = try EpubScreenHarness()
        defer { harness.close() }
        let screen = harness.screen
        screen.panels.toggle(.preferences)
        // Layout no longer overflows after the spacing controls moved to their own tab.
        screen.panels.selectedTab = .Text
        let sheet = EpubPreferencesSheet(screen: screen, slot: .init(sheetMaxHeight: 350, topBarInset: 64))
        let panelWidth = ReaderChromeDefaults.settingsWidth
        // In landscape the panel begins below the bar. Put the reference in that space.
        let depth = LoopSurfaceDepth(colors: EnvironmentValues().loopColors, oled: false, increasedContrast: false, readerPhone: false)
        let content = sheet.environment(\.readerGlassEnabled, false)
            .overlay(alignment: .topTrailing) {
                AppPanelHeader("Reading settings", actions: { EpubSettingsDone(action: {}) })
                    .environment(\.loopSheet, true).frame(width: panelWidth)
                    .foregroundStyle(EnvironmentValues().loopColors.onBackground)
                    // Clipping and shadow change gradient compositing on 1x displays.
                    // Apply both at full panel height before cropping the reference.
                    .background(alignment: .top) {
                        LoopPanelFill()
                            .clipShape(RoundedRectangle(cornerRadius: AppSheetMetrics.radius, style: .circular))
                            .shadow(color: depth.shadow, radius: depth.radius, y: depth.offset)
                            .frame(height: 393 - 64)
                    }
                    .clipped().allowsHitTesting(false)
            }.frame(width: 852, height: 393).appTheme(DesignTokens.graphite)
        let host = NSHostingView(rootView: content)
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 852, height: 393),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        window.orderFront(nil)
        defer { window.orderOut(nil); window.contentView = nil }
        host.layoutSubtreeIfNeeded()
        func scrollView(_ view: NSView) -> NSScrollView? {
            if let scroll = view as? NSScrollView,
               let rows = scroll.documentView, rows.bounds.height > scroll.documentVisibleRect.height { return scroll }
            return view.subviews.lazy.compactMap { scrollView($0) }.first
        }
        let scroll = try #require(scrollView(host))
        let rows = try #require(scroll.documentView)
        let header = CGRect(x: 852 - panelWidth + 8, y: 64, width: panelWidth - 16, height: 64)
        #expect(scroll.convert(scroll.bounds, to: host).minY > header.maxY) // Tabs above the rows.
        func pixels(_ rect: CGRect) throws -> Data {
            let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: rect))
            host.cacheDisplay(in: rect, to: bitmap)
            return Data(bytes: try #require(bitmap.bitmapData), count: bitmap.bytesPerRow * bitmap.pixelsHigh)
        }
        // The panel has rounded top corners and a hairline. Compare the title and Done inside them.
        let band = header.insetBy(dx: 4, dy: 12)
        let expected = try pixels(band.offsetBy(dx: 0, dy: -64))
        func checkHeader() throws {
            let actual = try pixels(band)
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
        #expect(screen.panels.isPreferencesOpen)
        let close = host.convert(CGPoint(x: 824, y: 100), to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(try #require(NSEvent.mouseEvent(with: type, location: close, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1)))
        }
        #expect(!screen.panels.isPreferencesOpen)
    }

    @Test func settingsTabsStayAtOneHeight() throws {
        let harness = try EpubScreenHarness()
        defer { harness.close() }
        let screen = harness.screen
        screen.panels.toggle(.preferences)
        let size = CGSize(width: 402, height: 874)
        let sheet = EpubPreferencesSheet(screen: screen, slot: .init(sheetMaxHeight: 610, windowHeight: size.height))
            .frame(width: size.width, height: size.height)
            .environment(\._accessibilityReduceMotion, true)
        let host = NSHostingView(rootView: sheet)
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: size),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        defer { window.orderOut(nil); window.contentView = nil }
        window.orderFront(nil)
        func scrollBody(_ view: NSView) -> NSScrollView? {
            if let scroll = view as? NSScrollView, scroll.bounds.height > 100 { return scroll }
            return view.subviews.lazy.compactMap { scrollBody($0) }.first
        }
        var frames: [CGRect] = []
        for tab in EpubPreferencesTab.allCases {
            screen.panels.selectedTab = tab
            host.layoutSubtreeIfNeeded()
            let scroll = try #require(scrollBody(host))
            frames.append(scroll.convert(scroll.bounds, to: host))
        }
        #expect(Set(frames.map(\.minY)).count == 1)
        #expect(Set(frames.map(\.height)).count == 1)
    }

    @Test func closeIdentifiers() throws {
        let harness = try EpubScreenHarness()
        defer { harness.close() }
        let screen = harness.screen
        for font in [false, true] {
            screen.panels.fontPickerOpen = font
            var tree = ""
            dump(EpubPreferencesPaneContent(screen: screen).body, to: &tree, maxDepth: 18, maxItems: 500)
            #expect(tree.contains("epub-preferences-sheet-close"))
        }
        var tree = ""
        dump(EpubTableOfContentsSheet(screen: screen, slot: .init(sheetMaxHeight: 350)).body,
             to: &tree, maxDepth: 18, maxItems: 500)
        #expect(tree.contains("epub-toc-sheet-close"))
    }
}
#endif
