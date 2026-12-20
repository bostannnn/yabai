import CoreModel
import FeatureReaderCore
import Foundation
import Testing
@testable import FeatureReaderEPUB

struct EpubFontSizeTests {
    @Test func restoreKeepsOldScalesAndClampsInvalidValues() throws {
        for (stored, expected) in [
            ("1.0", 1.0), ("1.1", 1.1), ("1.14", 1.14), ("1.125", 1.125),
            ("0.1", 0.5), ("3", 2.4), ("NaN", 1.0), ("bad", 1.0)
        ] {
            let session = ReaderSessionSnapshot(itemId: "epub", preferences: [EpubFontSizeKey: stored])
            let restored = try restoreEpubPreferences(session)
            #expect(restored.fontSize == expected)
            #expect(buildEpubPreferencesMap(restored)[EpubFontSizeKey] == String(expected))
        }
    }

    @MainActor @Test func midpointReachesNavigatorAndSurvivesReopen() throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        let item = h.screen.item
        #expect(h.screen.preferences.fontSize == 1)
        for (direction, expected) in [(1, 1.05), (1, 1.1), (-1, 1.05)] {
            let value = try stepEpubFontSize(h.screen.preferences.fontSize, direction: direction)
            h.screen.editPreferences { $0.fontSize = value }
            #expect(h.navigator.submitted.last?.navigatorPreferencesModel().fontSize == expected)
            #expect(h.store.getSession(item: item)?.preferences[EpubFontSizeKey] == String(expected))
        }
        h.screen.leave()

        let scope = ReaderTaskScope()
        let reopened = EpubReaderScreenState(item: item, scope: scope, sessionStore: h.store)
        defer { reopened.dispose(); scope.cancel() }
        try reopened.restore()
        reopened.publication = EpubFakePublication()
        let navigator = EpubFakeNavigator()
        reopened.attach(navigator)
        #expect(navigator.submitted.last?.fontSize == 1.05)
        reopened.configure(window: .init(width: 1180, height: 820), safeArea: .init(), appBackgroundIsLight: true)
        let rotated = try #require(navigator.submitted.last)
        #expect(rotated.layoutMode == .DoublePage)
        let scale = try #require(rotated.navigatorPreferencesModel().fontSize)
        #expect(scale == 1.05)
        #expect(epubNativeTextScaleScript(scale * 100).contains("'105.0%'"))
        #expect(epubFootnoteType(rotated).fontSize == 1.05)
        #if canImport(ReadiumNavigator)
        #expect(rotated.toNavigatorPreferences().fontSize == nil)
        #endif

        reopened.editPreferences { $0.typographyMode = .Original }
        let original = try #require(navigator.submitted.last)
        #expect(original.navigatorPreferencesModel().publisherStyles)
        #expect(original.navigatorPreferencesModel().fontSize == nil)
        #expect(epubFootnoteType(original).fontSize == 1)
        reopened.editPreferences { $0.typographyMode = .Custom }
        #expect(navigator.submitted.last?.navigatorPreferencesModel().fontSize == 1.05)
    }
}
