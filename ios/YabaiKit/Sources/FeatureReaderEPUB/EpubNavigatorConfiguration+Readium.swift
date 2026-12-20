#if canImport(ReadiumNavigator)
import Foundation
@preconcurrency import ReadiumNavigator
@preconcurrency import ReadiumShared
import UIKit
import YabaiUI

@MainActor enum EpubEditingActions {
    static let translate = EditingAction(title: "Translate", action: #selector(EpubNavigatorContainer.translateSelection))
    static let copy = EditingAction(title: "Copy", action: #selector(EpubNavigatorContainer.copySelection))
}

extension EpubNavigatorConfiguration {
    @MainActor func readium(preferences: EpubReaderPreferences) -> EPUBNavigatorViewController.Configuration {
        var declarations: [AnyHTMLFontFamilyDeclaration] = fonts.compactMap { declaration in
            guard let fontsDirectory else { return nil }
            let faces = declaration.faces.compactMap { face -> CSSFontFace? in
                guard let file = FileURL(url: fontsDirectory.appendingPathComponent(face.file)) else { return nil }
                return CSSFontFace(file: file, style: face.italic ? .italic : .normal,
                    weight: face.weight.lowerBound == face.weight.upperBound
                        ? .standard(face.weight.lowerBound == 700 ? .bold : .normal) : .variable(face.weight))
            }
            return CSSFontFamilyDeclaration(fontFamily: declaration.family.toReadiumFontFamily(),
                alternates: [FontFamily(rawValue: declaration.alternate)], fontFaces: faces).eraseToAnyHTMLFontFamilyDeclaration()
        }
        if let url = AppFonts.readerSansURL, let file = FileURL(url: url) {
            let face = CSSFontFace(file: file, style: .normal, weight: .variable(200...800))
            declarations.append(CSSFontFamilyDeclaration(fontFamily: EpubReaderFontFamily.Sans.toReadiumFontFamily(),
                alternates: [FontFamily(rawValue: "sans-serif")], fontFaces: [face]).eraseToAnyHTMLFontFamilyDeclaration())
        }
        return EPUBNavigatorViewController.Configuration(preferences: preferences.toNavigatorPreferences(),
            editingActions: [EpubEditingActions.translate, EpubEditingActions.copy],
            contentInset: [.compact: (40, 40), .regular: (56, 56)], fontFamilyDeclarations: declarations,
            readiumCSSRSProperties: CSSRSProperties(pageGutter: pageGutterPx.map(CSSPxLength.init),
                overrides: [SelectionBackgroundProperty: selectionBackground]))
    }
}
#endif
