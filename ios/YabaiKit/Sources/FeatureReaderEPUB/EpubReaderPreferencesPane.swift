let EpubPreferencesSheetTag = "epub-preferences-sheet"
enum EpubPreferencesTab: String, CaseIterable, Codable, EpubLabeledOption {
    case Text, Page, Layout
    var label: String { rawValue }
}
