import CoreModel
import YabaiUI

struct EpubResolvedPageColor: Hashable, Sendable { var color: ReaderPageColor; var isBookOwn: Bool }
func readerPageColorOrNull(_ name: String) -> ReaderPageColor? {
    if textEquals(name, "Light") { return .Paper }
    if textEquals(name, "Dark") { return .Black }
    return ReaderPageColor.allCases.first { textEquals($0.rawValue, name) }
}
func defaultEpubPageColor(lastPicked: String?, appBackgroundIsLight: Bool) -> ReaderPageColor {
    lastPicked.flatMap(readerPageColorOrNull) ?? (appBackgroundIsLight ? .Paper : .Black)
}
func resolveRestoredPageColor(restoredPreferences: EpubReaderPreferences, rawPreferences: ModelStringMap<String>, defaultColor: ReaderPageColor) -> EpubResolvedPageColor {
    let hasLegacy = rawPreferences[EpubThemeKey] != nil && rawPreferences[EpubThemeOverrideKey] == nil
    let own = restoredPreferences.themeOverride || hasLegacy
    return EpubResolvedPageColor(color: own ? restoredPreferences.theme : defaultColor, isBookOwn: own)
}
extension ReaderPageColor {
    func curlBack() -> AppRGBA { colors.isLight ? colors.page : colors.raised }
}
