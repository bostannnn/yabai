import CoreModel
import FeatureReaderCore
import Foundation
import Testing
import YabaiUI
@testable import FeatureReaderEPUB

struct EpubTypographyTests {
    @Test func fallbackHeadingsRespectPublisherAndLayout() {
        let single = epubFallbackHeadingScript(custom: true, singlePage: true)
        #expect(single.contains("ReadiumCSS-default.css") && single.contains("h2:not([style])"))
        let spread = epubFallbackHeadingScript(custom: true, singlePage: false)
        #expect(spread.contains("font-family: inherit") && !spread.contains("margin-block"))
        let publisher = epubFallbackHeadingScript(custom: false, singlePage: true)
        #expect(publisher.contains("remove()") && !publisher.contains("appendChild"))
    }

    @Test func newBooksAndLegacyPreferences() throws {
        let fresh = try restoreEpubPreferences(nil)
        #expect(fresh == EpubReaderPreferences())
        #expect(fresh.lineHeight == 1.45 && fresh.paragraphSpacing == 0.5 && fresh.paragraphIndent == 0)
        let session = ReaderSessionSnapshot(itemId: "epub", preferences: [
            EpubFontSizeKey: "2.35", EpubLineHeightKey: "1.5", EpubParagraphSpacingKey: "0", EpubParagraphIndentKey: "1"
        ])
        var restored = try restoreEpubPreferences(session)
        restored.theme = .Sepia
        #expect(buildEpubPreferencesMap(restored)[EpubFontSizeKey] == "2.35")
        #expect(restored.lineHeight == 1.5 && restored.paragraphSpacing == 0 && restored.paragraphIndent == 1)
        #expect(try stepEpubFontSize(restored.fontSize, direction: -1) == 2)
    }

    @Test func sizeAndLeadingRoundTripAtEveryStop() throws {
        #expect(EpubFontSizeSliderSteps == 29 && EpubLineHeightSliderSteps == 21)
        for size in stride(from: 50, through: 200, by: 5) {
            for leading in stride(from: 110, through: 220, by: 5) {
                let p = EpubReaderPreferences(fontSize: Double(size) / 100, lineHeight: Double(leading) / 100)
                let saved = ReaderSessionSnapshot(itemId: "epub", preferences: buildEpubPreferencesMap(p))
                #expect(try restoreEpubPreferences(saved) == p)
            }
        }
    }

    @MainActor @Test func publisherTemporarilyDisablesOverridesAndPaperSurvivesAppearanceChanges() throws {
        let h = try EpubScreenHarness()
        defer { h.close() }
        h.screen.editPreferences {
            $0.fontFamily = .Sans; $0.fontSize = 1.5; $0.lineHeight = 1.55
            $0.pageMargins = 2; $0.paragraphSpacing = 1; $0.paragraphIndent = 2; $0.textAlign = .Justify
        }
        h.screen.pickColor(.Sepia)
        h.screen.setPageNumbers(false)
        let custom = h.screen.preferences
        #expect(custom.navigatorPreferencesModel().fontFamily == "Manrope")
        #expect(AppFonts.readerSansURL != nil)
        h.screen.editPreferences { $0.typographyMode = .Original }
        let publisher = h.screen.preferences.navigatorPreferencesModel()
        #expect(publisher.publisherStyles && publisher.fontSize == nil && publisher.pageMargins == nil)
        h.screen.configure(window: h.screen.window, safeArea: h.screen.safeArea, appBackgroundIsLight: false)
        h.screen.editPreferences { $0.typographyMode = .Custom }
        #expect(h.screen.preferences == custom)
        #expect(try restoreEpubPreferences(h.store.getSession(item: h.screen.item)) == custom)
        #expect(!h.screen.display.pageNumbers.isVisibleFlow.value)
    }
}
