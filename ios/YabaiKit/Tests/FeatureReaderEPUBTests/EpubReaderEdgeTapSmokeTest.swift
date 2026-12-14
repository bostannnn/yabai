import CoreModel
import FeatureReaderCore
import Testing
import SwiftUI
import YabaiUI
@testable import FeatureReaderEPUB

/// The same six Android cases drive the actual screen owner and shared gesture machine.
/// Readium rendering and native recognizer arbitration still require the phone smoke run.
@MainActor struct EpubReaderEdgeTapSmokeTest {
    @Test func heldCurlAppearsAndCancelledTurnRestoresLiveReadiumLocation() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.editPreferences { $0.pageTurnStyle = .Curl; $0.layoutMode = .SinglePage; $0.layoutModeOverride = true }
        h.screen.hideChrome()
        let original = h.navigator.currentLocation
        func pointer(_ x: Float, _ time: Int64, _ down: Bool = true) -> ReaderPointerSample {
            .init(id: 1, position: .init(x: x, y: 426), pressed: down, timeMillis: time)
        }
        _ = h.screen.curl.receive([pointer(354, 0)])
        _ = h.screen.curl.receive([pointer(138, 100)])
        try await h.frames { h.screen.curl.session?.frames != nil }
        #expect(h.navigator.currentLocation != original)
        _ = h.screen.curl.receive([pointer(354, 200)])
        _ = h.screen.curl.receive([pointer(354, 220, false)])
        try await h.frames { h.screen.curl.session == nil }
        #expect(h.navigator.currentLocation?.href == original?.href)
        #expect(h.navigator.currentLocation?.locations.progression == original?.locations.progression)
        _ = h.screen.curl.receive([pointer(354, 300)])
        _ = h.screen.curl.receive([pointer(40, 380)])
        _ = h.screen.curl.receive([pointer(40, 390, false)])
        try await h.frames { h.navigator.currentLocation != original && h.screen.curl.session == nil }
        #expect(h.navigator.moves.allSatisfy { !$0.1 })
    }
    @Test func topCenterTapOnLiveEpubSurfaceShowsOverlay() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.hideChrome()
        try await EpubStripTapSurface(screen: h.screen).tap(at: .init(x: 196.5, y: 1), in: h.screen.window)
        #expect(h.screen.overlay.isVisible)
    }
    @Test func bottomCenterTapOnLiveEpubSurfaceShowsOverlay() async throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.hideChrome()
        try await EpubStripTapSurface(screen: h.screen).tap(at: .init(x: 196.5, y: 851), in: h.screen.window)
        #expect(h.screen.overlay.isVisible)
    }
    @Test func pickingAPageColourKeepsItForTheBookAndForBooksNotSet() throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.togglePreferences(); h.screen.pickColor(.Sepia)
        let saved = h.store.getSession(item: h.screen.item)?.preferences
        #expect(saved?[EpubThemeOverrideKey] == "true")
        #expect(saved?[EpubThemeKey] == ReaderPageColor.Sepia.rawValue)
        #expect(h.screen.display.pageColor.pickFlow.value.name == ReaderPageColor.Sepia.rawValue)
        let next = EpubReaderScreenState(item: epubScreenItem("another"), scope: h.scope, sessionStore: h.store, displayPreferences: h.screen.display)
        try next.restore()
        #expect(next.preferences.theme == .Sepia && !next.preferences.themeOverride)
    }
    @Test func autoLayoutClearsPersistedLayoutOverride() throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.pickPages(.Spread); h.screen.pickPages(.Auto)
        let saved = h.store.getSession(item: h.screen.item)?.preferences
        #expect(saved?[EpubLayoutOverrideKey] == "false")
        #expect(saved?[EpubLayoutModeKey] == EpubReaderLayoutMode.SinglePage.rawValue)
    }
    @Test func tableOfContentsButtonShowsBottomSheet() throws {
        let h = try EpubScreenHarness(); defer { h.close() }
        h.screen.toggleContents()
        #expect(h.screen.panels.isContentsOpen)
        let slot = readerChromeGeometry(window: h.screen.window, safeArea: h.screen.safeArea,
            dockHeight: ReaderDockDefaults.rowHeight, panelOpen: true).slot
        let content = EpubReaderChrome(screen: h.screen).panelContent(slot: slot)
        // This is the actual content factory passed to ReaderChromeFrame's panel slot.
        let contents: EpubTableOfContentsSheet = content.value.0
        #expect(contents.screen === h.screen)
        #expect(contents.slot == slot)
        #expect(contents.screen.panels.isContentsOpen)
        #expect(!content.value.1.screen.panels.isPreferencesOpen)
        let rendered = try #require(ImageRenderer(content: content.frame(width: 393, height: 852)).cgImage)
        let data = try #require(rendered.dataProvider?.data)
        let bytes = try #require(CFDataGetBytePtr(data))
        #expect((0..<CFDataGetLength(data)).contains { bytes[$0] != 0 })
    }
}
