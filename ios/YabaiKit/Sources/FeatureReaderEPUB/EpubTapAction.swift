import FeatureReaderCore

enum EpubTapAction: Hashable, Sendable { case Previous, Next, ToggleOverlay }
func resolveEpubTapAction(_ side: ReaderTapSide, _ readingProgression: EpubReadingProgression) -> EpubTapAction {
    let rtl = readingProgression == .RTL
    switch side { case .Left: return rtl ? .Next : .Previous; case .Right: return rtl ? .Previous : .Next; case .Middle: return .ToggleOverlay }
}
