#if canImport(ReadiumNavigator)
import Foundation
@preconcurrency import ReadiumNavigator
@preconcurrency import ReadiumShared
import UIKit

@MainActor enum EpubEditingActions {
    static let translate = EditingAction(title: "Translate", action: #selector(EpubNavigatorContainer.translateSelection))
    static let copy = EditingAction(title: "Copy", action: #selector(EpubNavigatorContainer.copySelection))
}

extension EpubNavigatorConfiguration {
    @MainActor func readium(preferences: EpubReaderPreferences) -> EPUBNavigatorViewController.Configuration {
        let declarations: [AnyHTMLFontFamilyDeclaration] = fonts.compactMap { declaration in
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
        return EPUBNavigatorViewController.Configuration(preferences: preferences.toNavigatorPreferences(),
            editingActions: [EpubEditingActions.translate, EpubEditingActions.copy],
            contentInset: [.compact: (40, 40), .regular: (56, 56)], fontFamilyDeclarations: declarations,
            readiumCSSRSProperties: CSSRSProperties(pageGutter: pageGutterPx.map(CSSPxLength.init),
                overrides: [SelectionBackgroundProperty: selectionBackground]))
    }
}
#endif
