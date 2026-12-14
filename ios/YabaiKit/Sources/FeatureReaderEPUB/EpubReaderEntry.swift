import CoreModel
import FeatureReaderCore

extension EpubPublicationModel {
    func readingOrderPositionFor(_ locator: EpubLocator) -> Int? { readingOrderIndexOf(locator).map { $0 + 1 } }
    func readingOrderIndexOf(_ locator: EpubLocator) -> Int? {
        let href = epubRemoveFragment(locator.href)
        return readingOrder.firstIndex { textEquals(epubRemoveFragment($0.href), href) }
    }
}
let EpubReaderSurfaceTag = "epub-reader-surface"
let EpubReaderOverlayTag = "epub-reader-overlay"
let EpubReaderViewportTag = "epub-reader-viewport"
protocol EpubLabeledOption: Hashable, Sendable { var label: String { get } }
enum EpubInitialLocatorState: Hashable, Sendable { case Loading, Ready(EpubLocator?) }
extension Optional where Wrapped == ReaderProgressSnapshot {
    func needsEpubProgressionLocator(_ serializedLocator: EpubLocator?) -> Bool {
        self != nil && serializedLocator == nil && self?.percent != nil
    }
}
func buildCurrentReaderLocator(locator: EpubLocator?, page: Int?, percent: Double) throws -> ReaderLocator {
    if let locator { return try buildReaderLocator(locator, page: page) }
    return ReaderLocator(locatorType: .CFI, page: page, percent: clamped(percent, 0, 1))
}
protocol EpubNavigationRequest: Hashable, Sendable { var id: Int { get } }
struct EpubProgressSeekRequest: EpubNavigationRequest { var id: Int; var progress: Float }
struct EpubTocNavigationRequest: EpubNavigationRequest { var id: Int; var link: EpubLink }
func defaultEpubLayoutMode(_ isLandscape: Bool) -> EpubReaderLayoutMode { isLandscape ? .DoublePage : .SinglePage }
