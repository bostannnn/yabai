import Testing
import Foundation
import CoreModel
import FeatureReaderCore
import YabaiUI
@testable import FeatureReaderEPUB

struct EpubReaderSessionCodecTest {

    @Test("readium locator round trips through reader snapshot")
    func test1() throws {
        let locator = EpubLocator(href: "/chapter-1.xhtml", mediaType: "application/xhtml+xml", title: "Opening", locations: .init(fragments: ["epubcfi(/6/2[chapter-1]!/4/2/14)"], progression: 0.2, position: 1, totalProgression: 0.35))
        let saved = try buildReaderLocator(locator)
        let restored = ReaderProgressSnapshot(itemId: "epub-1", locatorType: .CFI, cfi: saved.cfi, percent: saved.percent).toReadiumLocator()
        #expect(restored != nil)
        #expect(restored?.href == locator.href)
        #expect(restored?.mediaType == locator.mediaType)
        #expect(restored?.locations.fragments == locator.locations.fragments)
        #expect(restored?.locations.totalProgression == locator.locations.totalProgression)
    }
    @Test("saved locator carries the reading order index without changing the readium locator")
    func test2() throws {
        let locator = EpubLocator(href: "/chapter-4.xhtml", mediaType: "application/xhtml+xml", locations: .init(progression: 0.4, position: 145, totalProgression: 0.31))
        let saved = try buildReaderLocator(locator.withReadingOrderIndex(3))
        let restored = ReaderProgressSnapshot(itemId: "epub-1", locatorType: .CFI, cfi: saved.cfi).toReadiumLocator()
        #expect(epubReadingOrderIndexOf(saved.cfi) == 3)
        #expect(restored?.href == locator.href)
        #expect(restored?.locations.progression == locator.locations.progression)
        #expect(restored?.locations.position == locator.locations.position)
    }
    @Test("reading order index is absent from older saves and from non json values")
    func test3() throws {
        let locator = EpubLocator(href: "/chapter-4.xhtml", mediaType: "application/xhtml+xml")
        #expect(try epubReadingOrderIndexOf(buildReaderLocator(locator).cfi) == nil)
        #expect(epubReadingOrderIndexOf("epubcfi(/6/2!/4/2)") == nil)
        #expect(epubReadingOrderIndexOf(nil) == nil)
    }
    @Test("bare cfi does not synthesize invalid readium href")
    func test4() throws {
        #expect(ReaderProgressSnapshot(itemId: "epub-1", locatorType: .CFI, page: 3, cfi: "epubcfi(/6/2[chapter-1]!/4/2/14)", percent: 0.42).toReadiumLocator() == nil)
    }
    @Test("restore epub preferences clamps values")
    func test5() throws {
        let restored = try restoreEpubPreferences(ReaderSessionSnapshot(itemId: "epub-1", preferences: [EpubFontSizeKey: "8.0", EpubLineHeightKey: "0.2"]))
        #expect(abs(restored.fontSize - 2.4) < 0.0001)
        #expect(abs(restored.lineHeight - 1.1) < 0.0001)
    }
    @Test("legacy theme value does not imply explicit override in stored preferences")
    func test6() throws {
        let restored = try restoreEpubPreferences(ReaderSessionSnapshot(itemId: "epub-1", preferences: [EpubThemeKey: "Dark"]))
        #expect(restored.theme == .Black)
        #expect(!restored.themeOverride)
    }
    @Test("light and dark from before five colours open on paper and black")
    func test7() throws {
        #expect(readerPageColorOrNull("Light") == .Paper)
        #expect(readerPageColorOrNull("Dark") == .Black)
        #expect(readerPageColorOrNull("Sepia") == .Sepia)
        #expect(readerPageColorOrNull("Neon") == nil)
    }
    @Test("slider values from before the steps snap to the nearest step")
    func test8() throws {
        let restored = try restoreEpubPreferences(ReaderSessionSnapshot(itemId: "epub-1", preferences: [EpubLineHeightKey: "1.57", EpubPageMarginsKey: "1.4", EpubParagraphSpacingKey: "0.3", EpubParagraphIndentKey: "2.6"]))
        #expect(abs(restored.lineHeight - 1.55) < 0.0001)
        #expect(abs(restored.pageMargins - 1) < 0.0001)
        #expect(abs(restored.paragraphSpacing - 0.5) < 0.0001)
        #expect(abs(restored.paragraphIndent - 3) < 0.0001)
    }
    @Test("legacy layout value does not imply explicit override")
    func test9() throws {
        let restored = try restoreEpubPreferences(ReaderSessionSnapshot(itemId: "epub-1", preferences: [EpubLayoutModeKey: EpubReaderLayoutMode.DoublePage.rawValue]))
        #expect(restored.layoutMode == .DoublePage)
        #expect(!restored.layoutModeOverride)
    }
    @Test("legacy theme value is kept as the book's own colour")
    func test10() throws {
        let selection = resolveRestoredPageColor(restoredPreferences: EpubReaderPreferences(theme: .Paper, themeOverride: false), rawPreferences: [EpubThemeKey: "Light"], defaultColor: .Black)
        #expect(selection.color == .Paper)
        #expect(selection.isBookOwn)
    }
    @Test("a book without its own colour opens on the default")
    func test11() throws {
        let selection = resolveRestoredPageColor(restoredPreferences: EpubReaderPreferences(theme: .Paper, themeOverride: false), rawPreferences: [EpubThemeKey: "Paper", EpubThemeOverrideKey: "false"], defaultColor: .Sepia)
        #expect(selection.color == .Sepia)
        #expect(!selection.isBookOwn)
    }
    @Test("the default is the last pick, else paper or black by the app theme")
    func test12() throws {
        #expect(defaultEpubPageColor(lastPicked: "Dusk", appBackgroundIsLight: true) == .Dusk)
        #expect(defaultEpubPageColor(lastPicked: nil, appBackgroundIsLight: true) == .Paper)
        #expect(defaultEpubPageColor(lastPicked: nil, appBackgroundIsLight: false) == .Black)
    }
    @Test("readium gets the page colour's own page and text")
    func test13() throws {
        let sepia = EpubReaderPreferences(theme: .Sepia).navigatorPreferencesModel()
        let dusk = EpubReaderPreferences(theme: .Dusk).navigatorPreferencesModel()
        // Readium Swift Color stores RGB; Android's alpha byte is always FF for these palette values.
        #expect(sepia.backgroundColor == 0xF2E6CC)
        #expect(sepia.textColor == 0x3B2E1C)
        #expect(sepia.theme == "light")
        #expect(dusk.theme == "dark")
    }
    @Test("explicit theme and layout overrides are restored")
    func test14() throws {
        let restored = try restoreEpubPreferences(ReaderSessionSnapshot(itemId: "epub-1", preferences: [EpubThemeKey: ReaderPageColor.Grey.rawValue, EpubThemeOverrideKey: "true", EpubLayoutModeKey: EpubReaderLayoutMode.DoublePage.rawValue, EpubLayoutOverrideKey: "true"]))
        #expect(restored.theme == .Grey)
        #expect(restored.themeOverride)
        #expect(restored.layoutMode == .DoublePage)
        #expect(restored.layoutModeOverride)
    }
    @Test("preferences map persists override flags")
    func test15() throws {
        let preferences = buildEpubPreferencesMap(EpubReaderPreferences(typographyMode: .Custom, fontFamily: .OpenDyslexic, fontSize: 1.2, lineHeight: 1.7, pageMargins: 1.4, paragraphSpacing: 0.5, paragraphIndent: 1.2, textAlign: .Justify, theme: .Black, themeOverride: true, layoutMode: .DoublePage, layoutModeOverride: true))
        #expect(preferences[EpubThemeOverrideKey] == "true")
        #expect(preferences[EpubLayoutOverrideKey] == "true")
        #expect(preferences[EpubTypographyModeKey] == EpubTypographyMode.Custom.rawValue)
        #expect(preferences[EpubFontFamilyKey] == EpubReaderFontFamily.OpenDyslexic.rawValue)
        #expect(preferences[EpubTextAlignKey] == EpubReaderTextAlign.Justify.rawValue)
        #expect(preferences[EpubPageMarginsKey] == "1.4")
        #expect(preferences[EpubParagraphSpacingKey] == "0.5")
        #expect(preferences[EpubParagraphIndentKey] == "1.2")
    }
    @Test("page turn style is saved and restored and defaults to slide")
    func test16() throws {
        let saved = buildEpubPreferencesMap(EpubReaderPreferences(pageTurnStyle: .Curl))
        #expect(saved[EpubPageTurnStyleKey] == PageTurnStyle.Curl.rawValue)
        #expect(try restoreEpubPreferences(ReaderSessionSnapshot(itemId: "book", preferences: saved)).pageTurnStyle == .Curl)
        #expect(try restoreEpubPreferences(ReaderSessionSnapshot(itemId: "book", preferences: [:])).pageTurnStyle == .Slide)
        #expect(try restoreEpubPreferences(ReaderSessionSnapshot(itemId: "book", preferences: [EpubPageTurnStyleKey: "Fold"])).pageTurnStyle == .Slide)
    }
    @Test("original typography mode enables publisher styles and omits forced typography")
    func test17() throws {
        let preferences = EpubReaderPreferences(typographyMode: .Original, fontFamily: .OpenDyslexic, fontSize: 1.4, lineHeight: 1.8, pageMargins: 1.6, paragraphSpacing: 1, paragraphIndent: 2, textAlign: .Justify).navigatorPreferencesModel()
        #expect(preferences.publisherStyles)
        #expect(preferences.fontFamily == nil)
        #expect(preferences.fontSize == nil)
        #expect(preferences.lineHeight == nil)
        #expect(preferences.pageMargins == nil)
        #expect(preferences.paragraphSpacing == nil)
        #expect(preferences.paragraphIndent == nil)
        #expect(preferences.textAlign == nil)
    }
    @Test("custom typography mode maps font spacing and alignment to readium preferences")
    func test18() throws {
        let preferences = EpubReaderPreferences(typographyMode: .Custom, fontFamily: .IaWriterDuospace, fontSize: 1.25, lineHeight: 1.75, pageMargins: 1.5, paragraphSpacing: 0.8, paragraphIndent: 0, textAlign: .Justify).navigatorPreferencesModel()
        #expect(!preferences.publisherStyles)
        #expect(preferences.fontFamily == "IA Writer Duospace")
        #expect(abs((preferences.fontSize ?? 0) - 1.25) < 0.0001)
        #expect(abs((preferences.lineHeight ?? 0) - 1.75) < 0.0001)
        #expect(abs((preferences.pageMargins ?? 0) - 1.5) < 0.0001)
        #expect(abs((preferences.paragraphSpacing ?? 0) - 0.8) < 0.0001)
        #expect(abs(preferences.paragraphIndent ?? -1) < 0.0001)
        #expect(preferences.textAlign == "justify")
    }
    @Test("font size label presents readium scale as percent")
    func test19() throws {
        #expect(formatEpubFontSizeValue(1.25, locale: Locale(identifier: "en_US")) == "125%")
    }
    @Test("navigator configuration does not force readium css root font size")
    @MainActor func test20() {
        let configuration = EpubNavigatorConfiguration()
        #expect(!configuration.useReadiumCssFontSize)
        #expect(epubNativeTextScaleScript(125).contains("removeProperty('font-size')"))
        #expect(epubNativeTextScaleScript(125).contains("'125.0%'"))
        #if canImport(ReadiumNavigator)
        #expect(configuration.readium(preferences: .init(typographyMode: .Original)).preferences.fontSize == nil)
        #expect(configuration.readium(preferences: .init()).readiumCSSRSProperties.overrides[SelectionBackgroundProperty] == EpubSelectionHighlight.css)
        #endif
    }
    @Test("viewport padding script applies vertical body padding inside navigator")
    func test21() throws {
        let script = buildEpubViewportPaddingScript(32)
        #expect(script.contains("body.style.paddingTop = padding;"))
        #expect(script.contains("body.style.paddingBottom = padding;"))
        #expect(script.contains("var padding = '32px';"))
        #expect(!script.contains("paddingLeft"))
        #expect(!script.contains("paddingRight"))
    }
    @Test("viewport padding script widens the line-length cap with the text size")
    func test22() throws {
        #expect(buildEpubViewportPaddingScript(0).contains("'--RS__maxLineLength', '40.00rem', 'important'"))
        #expect(buildEpubViewportPaddingScript(0, textScale: 1.4).contains("'--RS__maxLineLength', '56.00rem', 'important'"))
        #expect(buildEpubViewportPaddingScript(0, textScale: 0.8).contains("'--RS__maxLineLength', '40.00rem', 'important'"))
    }
    @Test("viewport padding script clamps negative padding to zero")
    func test23() throws {
        #expect(buildEpubViewportPaddingScript(-8).contains("var padding = '0px';"))
    }
    @Test("tap action turns at the sides and opens the menu in the middle")
    func test24() throws {
        #expect(resolveEpubTapAction(.Left, .LTR) == .Previous)
        #expect(resolveEpubTapAction(.Middle, .LTR) == .ToggleOverlay)
        #expect(resolveEpubTapAction(.Right, .LTR) == .Next)
    }
    @Test("tap action mirrors the sides for rtl reading")
    func test25() throws {
        #expect(resolveEpubTapAction(.Left, .RTL) == .Next)
        #expect(resolveEpubTapAction(.Right, .RTL) == .Previous)
    }
}
