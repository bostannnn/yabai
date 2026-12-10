import FeatureReaderCore
import Foundation

let SelectionBackgroundProperty = "--RS__selectionBackgroundColor"
struct EpubFontFace: Hashable, Sendable {
    let file: String
    let italic: Bool
    let weight: ClosedRange<Int>
}
struct EpubFontDeclaration: Hashable, Sendable {
    let family: EpubReaderFontFamily
    let alternate: String
    let faces: [EpubFontFace]
}
/// Paths are relative to the factory's fonts directory, not to an application bundle.
let EpubBundledFontDeclarations: [EpubFontDeclaration] = [
    (.Literata, "literata", "Literata"), (.SourceSerif4, "source-serif-4", "SourceSerif4"),
    (.LibreBaskerville, "libre-baskerville", "LibreBaskerville"), (.CrimsonPro, "crimson-pro", "CrimsonPro"),
    (.CormorantGaramond, "cormorant-garamond", "CormorantGaramond"), (.Merriweather, "merriweather", "Merriweather")
].map { (family: EpubReaderFontFamily, directory: String, name: String) in
    EpubFontDeclaration(family: family, alternate: "serif", faces: [
        .init(file: "\(directory)/\(name)-Variable.ttf", italic: false, weight: 200...900),
        .init(file: "\(directory)/\(name)-Italic-Variable.ttf", italic: true, weight: 200...900)])
} + [.init(family: .AtkinsonHyperlegible, alternate: "sans-serif", faces: [
    .init(file: "atkinson-hyperlegible/AtkinsonHyperlegible-Regular.ttf", italic: false, weight: 400...400),
    .init(file: "atkinson-hyperlegible/AtkinsonHyperlegible-Italic.ttf", italic: true, weight: 400...400),
    .init(file: "atkinson-hyperlegible/AtkinsonHyperlegible-Bold.ttf", italic: false, weight: 700...700),
    .init(file: "atkinson-hyperlegible/AtkinsonHyperlegible-BoldItalic.ttf", italic: true, weight: 700...700)])]
struct EpubNavigatorConfiguration: Hashable, Sendable {
    var pageGutterPx: Double? = nil
    let useReadiumCssFontSize = false
    let selectionBackground = EpubSelectionHighlight.css
    var fontsDirectory: URL? = nil
    var fonts: [EpubFontDeclaration] { fontsDirectory == nil ? [] : EpubBundledFontDeclarations }
}
func epubPhoneContentInsets(safeArea: ReaderFrameInsets, landscape: Bool, sideStrip: Float = 0) -> ReaderFrameInsets {
    let strip = CGFloat(epubViewportSpacing(isLandscape: landscape, isCompact: true).containerInset)
    return .init(top: safeArea.top + strip, bottom: safeArea.bottom + strip,
                 leading: safeArea.leading + CGFloat(sideStrip), trailing: safeArea.trailing + CGFloat(sideStrip))
}
