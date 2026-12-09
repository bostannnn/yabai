import FeatureTranslation

struct EpubSelectionTranslation: Sendable {
    var openOnSelect: Bool
    var isOpen: Bool
    var onTranslate: @MainActor @Sendable (ReaderTextSelection) -> Void
    var onFollow: @MainActor @Sendable (ReaderTextSelection) -> Void
    var onCleared: @MainActor @Sendable () -> Void
}
func epubSelectionTranslation(session: TranslationSession, state: TranslationState?, isOpen: Bool, hideChrome: @escaping @MainActor @Sendable () -> Void) -> EpubSelectionTranslation {
    EpubSelectionTranslation(openOnSelect: state?.preferences.openOnSelect ?? true, isOpen: isOpen,
        onTranslate: { hideChrome(); session.open(selection: $0) },
        onFollow: { hideChrome(); session.follow(selection: $0) },
        onCleared: { if session.current.value?.selection.followsSelection == true { session.close() } })
}
