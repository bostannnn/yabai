import Foundation

func formatEpubFontSizeValue(_ value: Double, locale: Locale = .current) -> String {
    epubFormatDecimal(value * 100, places: 0, locale: locale) + "%"
}
