let EpubPreferencesSheetTag = "epub-preferences-sheet"
enum EpubPreferencesTab: String, CaseIterable, Codable, EpubLabeledOption {
    case Text, Spacing, Page, Layout
    var label: String { rawValue }
}
