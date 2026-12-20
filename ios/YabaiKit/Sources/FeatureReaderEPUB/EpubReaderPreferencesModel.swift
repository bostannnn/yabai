import CoreModel
import Foundation

enum EpubPagesChoice: String, CaseIterable, Sendable {
    case Auto, Scroll, Page, Spread
    var label: String { rawValue }
    var layoutMode: EpubReaderLayoutMode? {
        switch self { case .Auto: nil; case .Scroll: .Scroll; case .Page: .SinglePage; case .Spread: .DoublePage }
    }
}
func epubPagesChoice(useOrientationLayoutDefault: Bool, layoutMode: EpubReaderLayoutMode) -> EpubPagesChoice {
    if useOrientationLayoutDefault { return .Auto }
    switch layoutMode { case .Scroll: return .Scroll; case .SinglePage: return .Page; case .DoublePage: return .Spread }
}
func epubTypographyModeLabel(_ mode: EpubTypographyMode) -> String { mode == .Original ? "Book’s own" : "Custom" }
func epubTextAlignLabel(_ align: EpubReaderTextAlign) -> String {
    switch align { case .Default: "Auto"; case .Start: "Left"; case .Justify: "Justify" }
}
private let EpubFontSizePercentRange = 50...200
private let EpubFontSizeStepPercent = 5
/// Older installations supported 240%. Keep the stored size until the size control is touched.
let EpubLegacyFontSizeMax = 2.4
let EpubFontSizeSliderSteps = (EpubFontSizePercentRange.count - 1) / EpubFontSizeStepPercent - 1
let EpubFontSizeMin = Double(EpubFontSizePercentRange.lowerBound) / 100
let EpubFontSizeMax = Double(EpubFontSizePercentRange.upperBound) / 100

// Keep the stored Readium scale until the first tap, then step from the displayed percentage.
private func epubFontSizePercent(_ value: Double) throws -> Int {
    try epubRoundToInt(clamped(value, EpubFontSizeMin, EpubFontSizeMax) * 100)
}
func stepEpubFontSize(_ value: Double, direction: Int) throws -> Double {
    if value > EpubFontSizeMax && direction < 0 { return EpubFontSizeMax }
    let percent = try epubFontSizePercent(value) + clamped(direction, -1, 1) * EpubFontSizeStepPercent
    return Double(clamped(percent, EpubFontSizePercentRange.lowerBound, EpubFontSizePercentRange.upperBound)) / 100
}
func canStepEpubFontSize(_ value: Double, direction: Int) throws -> Bool {
    let percent = try epubFontSizePercent(value)
    return (direction < 0 && percent > EpubFontSizePercentRange.lowerBound)
        || (direction > 0 && percent < EpubFontSizePercentRange.upperBound)
}
struct EpubStep: Hashable, Sendable {
    var label: String
    var value: Double
    static func == (a: Self, b: Self) -> Bool { textEquals(a.label, b.label) && a.value.bitPattern == b.value.bitPattern }
    func hash(into h: inout Hasher) { h.combine(textKey(label)); h.combine(value.bitPattern) }
}
extension Array where Element == EpubStep {
    func nearest(_ value: Double) throws -> EpubStep {
        guard var best = first else { throw EpubModelError.emptySteps }
        for step in dropFirst() where abs(step.value - value) < abs(best.value - value) { best = step }
        return best
    }
}
let EpubMarginSteps = [EpubStep(label: "Narrow", value: 0.5), EpubStep(label: "Normal", value: 1), EpubStep(label: "Wide", value: 2)]
let EpubParagraphSpacingSteps = [EpubStep(label: "None", value: 0), EpubStep(label: "Small", value: 0.5), EpubStep(label: "Medium", value: 1), EpubStep(label: "Large", value: 1.5)]
let EpubParagraphIndentSteps = [EpubStep(label: "None", value: 0), EpubStep(label: "Small", value: 1), EpubStep(label: "Medium", value: 2), EpubStep(label: "Large", value: 3)]
let EpubLineHeightMin = 1.1
let EpubLineHeightMax = 2.2
let EpubLineHeightSliderSteps = 21
func snapEpubLineHeight(_ value: Double) throws -> Double {
    clamped(Double(try epubRoundToInt(value * 20)) / 20, EpubLineHeightMin, EpubLineHeightMax)
}
func formatEpubLineHeight(_ value: Double, locale: Locale = .current) -> String { epubFormatDecimal(value, places: 2, locale: locale) }

/// Kotlin roundToInt throws for NaN, saturates to Int32, and rounds ties toward positive infinity.
func epubRoundToInt(_ value: Double) throws -> Int {
    if value.isNaN { throw EpubModelError.notANumber }
    return kotlinInt(floor(value + 0.5))
}
/// Java Formatter rounds the decimal representation of the promoted Double half up.
func epubFormatDecimal(_ value: Double, places: Int, locale: Locale) -> String {
    if value.isNaN { return "NaN" }
    if value.isInfinite { return value.sign == .minus ? "-Infinity" : "Infinity" }
    var decimal = Decimal(string: String(abs(value)), locale: Locale(identifier: "en_US_POSIX")) ?? 0
    var rounded = Decimal()
    NSDecimalRound(&rounded, &decimal, places, .plain)
    let formatter = NumberFormatter()
    formatter.locale = locale
    formatter.numberStyle = .decimal
    formatter.usesGroupingSeparator = false
    formatter.minimumFractionDigits = places
    formatter.maximumFractionDigits = places
    let body = formatter.string(from: NSDecimalNumber(decimal: rounded)) ?? NSDecimalNumber(decimal: rounded).stringValue
    return (value.sign == .minus ? "-" : "") + body
}
