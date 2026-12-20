import CoreModel
import FeatureReaderCore
import Foundation
import YabaiUI

let EpubTypographyModeKey = "epub.typographyMode"
let EpubFontFamilyKey = "epub.fontFamily"
let EpubFontSizeKey = "epub.fontSize"
let EpubLineHeightKey = "epub.lineHeight"
let EpubPageMarginsKey = "epub.pageMargins"
let EpubParagraphSpacingKey = "epub.paragraphSpacing"
let EpubParagraphIndentKey = "epub.paragraphIndent"
let EpubTextAlignKey = "epub.textAlign"
let EpubThemeKey = "epub.theme"
let EpubThemeOverrideKey = "epub.themeOverride"
let EpubLayoutModeKey = "epub.layoutMode"
let EpubLayoutOverrideKey = "epub.layoutOverride"
let EpubPageTurnStyleKey = "epub.pageTurn"
private let ReadingOrderIndexKey = "readingOrderIndex"

struct EpubReaderPreferences: Hashable, Sendable {
    var typographyMode: EpubTypographyMode = .Custom
    var fontFamily: EpubReaderFontFamily = .Serif
    var fontSize: Double = 1
    var lineHeight: Double = 1.45
    var pageMargins: Double = 1
    var paragraphSpacing: Double = 0.5
    var paragraphIndent: Double = 0
    var textAlign: EpubReaderTextAlign = .Default
    var theme: ReaderPageColor = .Paper
    var themeOverride = false
    var layoutMode: EpubReaderLayoutMode = .Scroll
    var layoutModeOverride = false
    var pageTurnStyle: PageTurnStyle = .Slide
}
func restoreEpubPreferences(_ session: ReaderSessionSnapshot?) throws -> EpubReaderPreferences {
    let p = session?.preferences ?? [:]
    return try EpubReaderPreferences(
        typographyMode: p[EpubTypographyModeKey].flatMap(EpubTypographyMode.init(rawValue:)) ?? .Custom,
        fontFamily: p[EpubFontFamilyKey].flatMap(EpubReaderFontFamily.init(rawValue:)) ?? .Serif,
        fontSize: p[EpubFontSizeKey].flatMap(epubDoubleOrNull).map {
            $0.isNaN ? 1 : clamped($0, EpubFontSizeMin, EpubLegacyFontSizeMax)
        } ?? 1,
        lineHeight: p[EpubLineHeightKey].flatMap(epubDoubleOrNull).map(snapEpubLineHeight) ?? 1.45,
        pageMargins: p[EpubPageMarginsKey].flatMap(epubDoubleOrNull).map { try EpubMarginSteps.nearest($0).value } ?? 1,
        paragraphSpacing: p[EpubParagraphSpacingKey].flatMap(epubDoubleOrNull).map { try EpubParagraphSpacingSteps.nearest($0).value } ?? 0.5,
        paragraphIndent: p[EpubParagraphIndentKey].flatMap(epubDoubleOrNull).map { try EpubParagraphIndentSteps.nearest($0).value } ?? 0,
        textAlign: p[EpubTextAlignKey].flatMap(EpubReaderTextAlign.init(rawValue:)) ?? .Default,
        theme: p[EpubThemeKey].flatMap(readerPageColorOrNull) ?? .Paper,
        themeOverride: p[EpubThemeOverrideKey].map { textEquals($0, "true") } ?? false,
        layoutMode: p[EpubLayoutModeKey].flatMap(EpubReaderLayoutMode.init(rawValue:)) ?? .Scroll,
        layoutModeOverride: p[EpubLayoutOverrideKey].map { textEquals($0, "true") } ?? false,
        pageTurnStyle: p[EpubPageTurnStyleKey].flatMap(PageTurnStyle.init(rawValue:)) ?? .Slide)
}
func buildEpubPreferencesMap(_ p: EpubReaderPreferences) -> ModelStringMap<String> {
    [EpubTypographyModeKey: p.typographyMode.rawValue, EpubFontFamilyKey: p.fontFamily.rawValue,
     EpubFontSizeKey: String(p.fontSize), EpubLineHeightKey: String(p.lineHeight), EpubPageMarginsKey: String(p.pageMargins),
     EpubParagraphSpacingKey: String(p.paragraphSpacing), EpubParagraphIndentKey: String(p.paragraphIndent),
     EpubTextAlignKey: p.textAlign.rawValue, EpubThemeKey: p.theme.rawValue, EpubThemeOverrideKey: String(p.themeOverride),
     EpubLayoutModeKey: p.layoutMode.rawValue, EpubLayoutOverrideKey: String(p.layoutModeOverride), EpubPageTurnStyleKey: p.pageTurnStyle.rawValue]
}
extension ReaderProgressSnapshot {
    func toReadiumLocator() -> EpubLocator? {
        guard locatorType == .CFI, let cfi else { return nil }
        return deserializeLocator(cfi)
    }
}
func buildReaderLocator(_ locator: EpubLocator) throws -> ReaderLocator { try buildReaderLocator(locator, page: locator.locations.position) }
func buildReaderLocator(_ locator: EpubLocator, page: Int?) throws -> ReaderLocator {
    ReaderLocator(locatorType: .CFI, page: page, cfi: try locator.jsonString(), percent: locator.locations.totalProgression ?? locator.locations.progression)
}
private func deserializeLocator(_ serialized: String) -> EpubLocator? { EpubLocator.fromJSON(serialized) }
extension EpubLocator {
    func withReadingOrderIndex(_ index: Int?) -> Self {
        guard let index, index >= 0 else { return self }
        return copy { $0.locations.otherLocations[ReadingOrderIndexKey] = .number(Double(index)) }
    }
}
public func epubReadingOrderIndexOf(_ serializedLocator: String?) -> Int? {
    guard let serializedLocator, !trimmed(serializedLocator).isEmpty,
          let json = try? JSONDecoder().decode(EpubJSONValue.self, from: Data(serializedLocator.utf8)),
          let number = json.object?["locations"]?.object?[ReadingOrderIndexKey]?.number else { return nil }
    let index = kotlinInt(number)
    return index >= 0 ? index : nil
}
private func epubDoubleOrNull(_ value: String) -> Double? {
    // Reuse the reader's Java syntax validation; parse as Double to retain its precision.
    guard readerFloatOrNull(value) != nil else { return nil }
    var text = value.trimmingCharacters(in: CharacterSet(charactersIn: "\u{0}"..."\u{20}"))
    if let last = text.last, "fFdD".contains(last) { text.removeLast() }
    if text == "+NaN" || text == "-NaN" { return .nan }
    return Double(text)
}
enum EpubTypographyMode: String, CaseIterable, Codable, EpubLabeledOption { case Original, Custom; var label: String { rawValue } }
enum EpubReaderFontCategory: String, CaseIterable, Sendable {
    case System, Accessibility, Reader
    var sectionLabel: String { switch self { case .System: "Publisher and system"; case .Accessibility: "Accessibility"; case .Reader: "Reader fonts" } }
}
enum EpubReaderFontFamily: String, CaseIterable, Codable, EpubLabeledOption {
    case Serif, Sans, Monospace, OpenDyslexic, AccessibleDfa, IaWriterDuospace, AtkinsonHyperlegible, Literata, SourceSerif4, LibreBaskerville, CrimsonPro, CormorantGaramond, Merriweather
    var label: String {
        switch self {
        case .AccessibleDfa: "AccessibleDfA"
        case .AtkinsonHyperlegible: "Atkinson Hyperlegible"
        case .IaWriterDuospace: "iA Writer Duospace"
        case .SourceSerif4: "Source Serif 4"
        case .LibreBaskerville: "Libre Baskerville"
        case .CrimsonPro: "Crimson Pro"
        case .CormorantGaramond: "Cormorant Garamond"
        default: rawValue
        }
    }
    var readiumName: String {
        switch self { case .Serif: "Georgia"; case .Sans: "Manrope"; case .Monospace: "monospace"; case .IaWriterDuospace: "IA Writer Duospace"; default: label }
    }
    var category: EpubReaderFontCategory {
        switch self { case .Serif, .Sans, .Monospace: .System; case .OpenDyslexic, .AccessibleDfa, .AtkinsonHyperlegible: .Accessibility; default: .Reader }
    }
    var previewAssetPath: String? {
        switch self {
        case .AtkinsonHyperlegible: "fonts/atkinson-hyperlegible/AtkinsonHyperlegible-Regular.ttf"
        case .Literata: "fonts/literata/Literata-Variable.ttf"
        case .SourceSerif4: "fonts/source-serif-4/SourceSerif4-Variable.ttf"
        case .LibreBaskerville: "fonts/libre-baskerville/LibreBaskerville-Variable.ttf"
        case .CrimsonPro: "fonts/crimson-pro/CrimsonPro-Variable.ttf"
        case .CormorantGaramond: "fonts/cormorant-garamond/CormorantGaramond-Variable.ttf"
        case .Merriweather: "fonts/merriweather/Merriweather-Variable.ttf"
        default: nil
        }
    }
}
enum EpubReaderTextAlign: String, CaseIterable, Codable, EpubLabeledOption {
    case Default, Start, Justify
    var label: String { switch self { case .Default: "Default"; case .Start: "Left"; case .Justify: "Justified" } }
}
enum EpubReaderLayoutMode: String, CaseIterable, Codable, EpubLabeledOption {
    case Scroll, SinglePage, DoublePage
    var label: String { switch self { case .Scroll: "Scroll"; case .SinglePage: "Page"; case .DoublePage: "Spread" } }
}

extension EpubReaderPreferences {
    func navigatorPreferencesModel() -> EpubNavigatorPreferencesModel {
        let custom = typographyMode == .Custom
        func rgb(_ color: AppRGBA) -> Int {
            (Int((color.red * 255).rounded()) << 16) | (Int((color.green * 255).rounded()) << 8) | Int((color.blue * 255).rounded())
        }
        return EpubNavigatorPreferencesModel(fontFamily: custom ? fontFamily.readiumName : nil,
            fontSize: custom ? fontSize : nil, lineHeight: custom ? lineHeight : nil, pageMargins: custom ? pageMargins : nil,
            paragraphSpacing: custom ? paragraphSpacing : nil, paragraphIndent: custom ? paragraphIndent : nil,
            textAlign: custom ? textAlign.readiumName : nil, scroll: layoutMode == .Scroll,
            columnCount: layoutMode == .Scroll ? "auto" : (layoutMode == .SinglePage ? "1" : "2"),
            publisherStyles: typographyMode == .Original, spread: layoutMode == .DoublePage ? "always" : "never",
            theme: theme.colors.isLight ? "light" : "dark", backgroundColor: rgb(theme.colors.page), textColor: rgb(theme.colors.text))
    }
}
extension EpubReaderTextAlign {
    var readiumName: String? { switch self { case .Default: nil; case .Start: "start"; case .Justify: "justify" } }
}
