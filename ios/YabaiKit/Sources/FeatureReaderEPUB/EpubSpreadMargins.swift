import CoreModel

func usesEpubSpreadMargins(isReflowableSpread: Bool, windowWidthDp: Int) -> Bool { isReflowableSpread && windowWidthDp >= EpubSpreadMarginsMinWindowWidthDp }
func epubSpreadSideStrip(usesSpreadMargins: Bool, pageMargins: Double?) -> Float {
    usesSpreadMargins ? Float(EpubSpreadPageGutterPx * clamped(pageMargins ?? 1, 0, EpubSpreadMaxPageMargins)) : 0
}
let EpubSpreadPageGutterPx = 32.0
let EpubSpreadMaxPageMargins = EpubMarginSteps.map(\.value).max() ?? 0
let EpubSpreadMarginsMinWindowWidthDp = 960 + 2 * Int(EpubSpreadPageGutterPx * EpubSpreadMaxPageMargins)
